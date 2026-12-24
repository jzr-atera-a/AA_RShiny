"""UDP link to a Tello / Tello EDU / RoboMaster TT (or the simulator, which speaks the same SDK).

- One command socket: commands go to <drone>:8889, replies ("ok", "error ...", or a value) come back to the same
  socket. Commands are sent one at a time and wait for their reply; "rc" is fire-and-forget (no reply).
- One state socket bound to 8890 (configurable for the simulator): the drone pushes its state ~10 times a second.
- Keep-alive: the drone lands by itself after 15 s without a command, so when nothing else is sent a cheap read
  ("battery?") goes out every 4 s.
"""
import logging
import socket
import threading
import time

from . import sdk

log = logging.getLogger("drone.link")


class LinkError(Exception):
    pass


class StatePort(object):
    """One UDP socket for a state port, shared by every drone link on it. Two Tello EDUs in station mode both push
    their state to <this computer>:8890; packets go to the link whose drone IP sent them. A single link also gets
    packets from any address (a Tello on its own Wi-Fi answers from 192.168.10.1)."""
    _ports = {}
    _lock = threading.Lock()

    @classmethod
    def get(cls, bind_ip, port):
        with cls._lock:
            key = (bind_ip, int(port))
            sp = cls._ports.get(key)
            if sp is None:
                sp = cls._ports[key] = cls(bind_ip, int(port))
            return sp

    def __init__(self, bind_ip, port):
        self.key = (bind_ip, port)
        self.subs = {}               # drone ip -> callback(state_text)
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self.sock.bind((bind_ip, port))
        self.sock.settimeout(0.3)
        self.unrouted = 0
        self._stop = threading.Event()
        threading.Thread(target=self._run, daemon=True, name="tello-state-%d" % port).start()

    def subscribe(self, ip, fn):
        with self._lock:
            self.subs[ip] = fn

    def unsubscribe(self, ip):
        with self._lock:
            self.subs.pop(ip, None)
            if not self.subs:
                self._stop.set()
                StatePort._ports.pop(self.key, None)
                try:
                    self.sock.close()
                except OSError:
                    pass

    def _run(self):
        while not self._stop.is_set():
            try:
                data, addr = self.sock.recvfrom(4096)
            except socket.timeout:
                continue
            except OSError:
                return
            fn = self.subs.get(addr[0])
            if fn is None and len(self.subs) == 1:
                fn = next(iter(self.subs.values()))
            if fn is None:
                self.unrouted += 1
                continue
            fn(data.decode("utf-8", "replace"))


class TelloLink(object):
    def __init__(self, ip=sdk.DEFAULT_IP, cmd_port=sdk.CMD_PORT, state_port=sdk.STATE_PORT, bind_ip="0.0.0.0", timeout_s=7.0):
        self.ip, self.cmd_port, self.state_port = ip, int(cmd_port), int(state_port)
        self.timeout_s = float(timeout_s)
        self.state = {}
        self.state_time = 0.0
        self.state_count = 0
        self.sdk_version = None
        self.last_sent = 0.0
        self.last_reply = ""
        self.errors = 0
        self._cmd_lock = threading.Lock()
        self._reply = None
        self._reply_evt = threading.Event()
        self._stop = threading.Event()
        self.cmd = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.cmd.bind((bind_ip, 0))
        self.cmd.settimeout(0.3)
        self.port = StatePort.get(bind_ip, self.state_port)
        self.port.subscribe(self.ip, self._on_state)
        self._threads = [threading.Thread(target=self._recv_cmd, daemon=True, name="tello-reply"),
                         threading.Thread(target=self._keepalive, daemon=True, name="tello-keepalive")]
        for t in self._threads:
            t.start()

    @property
    def local_cmd_port(self):
        return self.cmd.getsockname()[1]

    def _recv_cmd(self):
        while not self._stop.is_set():
            try:
                data, _ = self.cmd.recvfrom(2048)
            except socket.timeout:
                continue
            except OSError:
                return
            self._reply = data.decode("utf-8", "replace").strip()
            self._reply_evt.set()

    def _on_state(self, text):
        s = sdk.parse_state(text)
        if s:
            self.state, self.state_time = s, time.time()
            self.state_count += 1

    def _keepalive(self):
        while not self._stop.is_set():
            self._stop.wait(1.0)
            if self._stop.is_set():
                return
            if time.time() - self.last_sent > 4.0 and not self._cmd_lock.locked():
                try:
                    self.send("battery?", timeout_s=2.0, retries=0)
                except LinkError:
                    pass

    def _raw(self, text):
        self.cmd.sendto(text.encode("utf-8"), (self.ip, self.cmd_port))
        self.last_sent = time.time()

    def send(self, text, timeout_s=None, retries=1):
        """Sends a command and returns its reply. Raises LinkError on no reply or an 'error' reply."""
        to = self.timeout_s if timeout_s is None else timeout_s
        with self._cmd_lock:
            for attempt in range(retries + 1):
                self._reply_evt.clear()
                self._reply = None
                self._raw(text)
                if self._reply_evt.wait(to):
                    r = self._reply or ""
                    self.last_reply = r
                    if r.lower().startswith("error"):
                        self.errors += 1
                        raise LinkError("%s -> %s" % (text, r))
                    return r
                # movement commands must not be repeated blindly: only reads and mode commands are retried
                if not (text.endswith("?") or text in ("command", "streamoff", "streamon", "mon", "moff")):
                    break
            self.errors += 1
            raise LinkError("no reply to %r within %.0f s" % (text, to))

    def send_rc(self, lr, fb, ud, yaw):
        self._raw(sdk.rc(lr, fb, ud, yaw))

    def enter_sdk(self):
        """'command' puts the drone in SDK mode; then reads its SDK version (EDU/TT answer 'sdk?')."""
        self.send("command", timeout_s=5.0, retries=2)
        try:
            self.sdk_version = self.send("sdk?", timeout_s=3.0, retries=0)
        except LinkError:
            self.sdk_version = "1.3 (Tello)"
        return self.sdk_version

    def state_age(self):
        return time.time() - self.state_time if self.state_time else float("inf")

    def close(self):
        self._stop.set()
        self.port.unsubscribe(self.ip)
        try:
            self.cmd.close()
        except OSError:
            pass
