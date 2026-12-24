#!/usr/bin/env python3
"""
AeraGuard Console: Meta Quest 3 server (python_backend/quest_server.py)

Serves the WebXR viewer (www/quest) over HTTPS to the Quest Browser on the site Wi-Fi, plus the scene, live and
dashboard files the console writes (data/quest/*.json). WebXR needs a secure page, so this runs HTTPS with a
self-signed certificate made on first start (kept in data/quest/certs, never shipped). The headset accepts the
certificate once in the browser's warning page.

  python quest_server.py serve --web ../www/quest --data <data/quest> --port 8450
  python quest_server.py make-cert --data <data/quest>

The token comes from the environment (AERAGUARD_QUEST_TOKEN, 16+ characters). The viewer page itself holds no data;
every /api/ call needs the header X-Quest-Token. The address the console shows carries the token after '#', which
the browser does not send to the server or write to its logs.

Standard library only (ssl, http.server); the certificate is made with the 'cryptography' package if installed,
else with the openssl command.
"""
import argparse
import datetime
import hashlib
import hmac
import ipaddress
import json
import mimetypes
import os
import shutil
import socket
import ssl
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
# 1.9.1: always talk UTF-8 to the console (Windows pipes default to the ANSI code page)
for _s in (sys.stdout, sys.stderr):
    try:
        _s.reconfigure(encoding="utf-8", errors="replace")
    except (AttributeError, ValueError):
        pass

VERSION = "1.0.0"
ALLOWED_EXT = {".html", ".js", ".mjs", ".css", ".png", ".jpg", ".svg", ".json", ".txt", ".ico", ".glb", ".webp"}
API_FILES = {"scene": "scene.json", "live": "live.json", "panels": "panels.json"}


def lan_addresses():
    out = []
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("10.255.255.255", 1))          # no packet is sent: picks the interface of the default route
        out.append(s.getsockname()[0])
        s.close()
    except OSError:
        pass
    try:
        for info in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET):
            a = info[4][0]
            if a not in out and not a.startswith("127."):
                out.append(a)
    except OSError:
        pass
    return out or ["127.0.0.1"]


def cert_paths(data):
    d = os.path.join(data, "certs")
    return d, os.path.join(d, "quest_cert.pem"), os.path.join(d, "quest_key.pem")


def fingerprint(cert_file):
    with open(cert_file, "rb") as f:
        der = ssl.PEM_cert_to_DER_cert(f.read().decode("ascii"))
    return hashlib.sha256(der).hexdigest()


def make_cert(data, hosts=None):
    """A self-signed certificate for this computer's addresses (valid 2 years). Returns (cert, key, how)."""
    d, cert, key = cert_paths(data)
    os.makedirs(d, exist_ok=True)
    hosts = list(dict.fromkeys((hosts or []) + lan_addresses() + ["127.0.0.1", "localhost", socket.gethostname()]))
    try:
        from cryptography import x509
        from cryptography.hazmat.primitives import hashes, serialization
        from cryptography.hazmat.primitives.asymmetric import ec
        from cryptography.x509.oid import NameOID
        k = ec.generate_private_key(ec.SECP256R1())
        name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "AeraGuard Console Quest viewer")])
        alt = []
        for h in hosts:
            try:
                alt.append(x509.IPAddress(ipaddress.ip_address(h)))
            except ValueError:
                alt.append(x509.DNSName(h))
        now = datetime.datetime.now(datetime.timezone.utc)
        c = (x509.CertificateBuilder().subject_name(name).issuer_name(name).public_key(k.public_key())
             .serial_number(x509.random_serial_number()).not_valid_before(now - datetime.timedelta(minutes=5))
             .not_valid_after(now + datetime.timedelta(days=730))
             .add_extension(x509.SubjectAlternativeName(alt), critical=False)
             .add_extension(x509.BasicConstraints(ca=False, path_length=None), critical=True)
             .sign(k, hashes.SHA256()))
        with open(key, "wb") as f:
            f.write(k.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()))
        with open(cert, "wb") as f:
            f.write(c.public_bytes(serialization.Encoding.PEM))
        how = "cryptography"
    except ImportError:
        exe = shutil.which("openssl")
        if not exe:
            raise RuntimeError("Cannot make the certificate: install the Python package 'cryptography' (pip install cryptography) or openssl")
        san = ",".join(("IP:" + h) if _is_ip(h) else ("DNS:" + h) for h in hosts)
        subprocess.run([exe, "req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:prime256v1", "-nodes",
                        "-keyout", key, "-out", cert, "-days", "730", "-subj", "/CN=AeraGuard Console Quest viewer",
                        "-addext", "subjectAltName=" + san], check=True, capture_output=True)
        how = "openssl"
    try:
        os.chmod(key, 0o600)
    except OSError:
        pass
    return cert, key, how


def _is_ip(h):
    try:
        ipaddress.ip_address(h)
        return True
    except ValueError:
        return False


class QuestServer(object):
    def __init__(self, web, data, token):
        self.web = os.path.realpath(web)
        self.data = os.path.realpath(data)
        self.token = token
        self.started = time.time()
        self.requests = {"scene": 0, "live": 0, "panels": 0}
        self.clients = {}               # address -> last seen (headsets and browsers that read the live file)
        self.lock = threading.Lock()

    def seen(self, addr, what):
        with self.lock:
            self.requests[what] = self.requests.get(what, 0) + 1
            self.clients[addr] = time.time()

    def stats(self):
        now = time.time()
        with self.lock:
            live = {a: round(now - t, 1) for a, t in self.clients.items() if now - t < 30}
            return {"ok": True, "version": VERSION, "uptime_s": round(now - self.started), "requests": dict(self.requests),
                    "viewers": live}


def make_handler(qs):
    class H(BaseHTTPRequestHandler):
        server_version = "AeraGuardQuest/" + VERSION
        sys_version = ""

        def log_message(self, fmt, *args):       # quiet: no request lines (they would show paths, never the token)
            pass

        def _send(self, code, body, ctype="application/json", extra=None):
            if isinstance(body, (dict, list)):
                body = json.dumps(body).encode("utf-8")
            elif isinstance(body, str):
                body = body.encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", ctype)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("Referrer-Policy", "no-referrer")
            for k, v in (extra or {}).items():
                self.send_header(k, v)
            self.end_headers()
            if self.command != "HEAD":
                self.wfile.write(body)

        def _authed(self):
            got = self.headers.get("X-Quest-Token", "")
            return bool(qs.token) and hmac.compare_digest(got.encode("utf-8"), qs.token.encode("utf-8"))

        def do_HEAD(self):
            self.do_GET()

        def do_GET(self):
            path = self.path.split("?", 1)[0].split("#", 1)[0]
            if path in ("/", "/quest"):
                return self._send(302, b"", "text/plain", {"Location": "/quest/"})
            if path == "/health":
                return self._send(200, {"ok": True, "service": "aeraguard-quest", "version": VERSION})
            if path.startswith("/api/"):
                what = path[5:]
                if not self._authed():
                    return self._send(401, {"error": "token needed: open the address the console shows (it ends in #k=...)"})
                if what == "stats":
                    return self._send(200, qs.stats())
                fn = API_FILES.get(what)
                if not fn:
                    return self._send(404, {"error": "not found"})
                qs.seen(self.client_address[0], what)
                f = os.path.join(qs.data, fn)
                if not os.path.exists(f):
                    return self._send(404, {"error": "the console has not written %s yet" % fn})
                with open(f, "rb") as fh:
                    return self._send(200, fh.read())
            if path.startswith("/quest/"):
                rel = path[len("/quest/"):] or "index.html"
                f = os.path.realpath(os.path.join(qs.web, rel))
                if not f.startswith(qs.web + os.sep) or not os.path.isfile(f):
                    return self._send(404, {"error": "not found"})
                ext = os.path.splitext(f)[1].lower()
                if ext not in ALLOWED_EXT:
                    return self._send(404, {"error": "not found"})
                ctype = "text/javascript" if ext in (".js", ".mjs") else (mimetypes.guess_type(f)[0] or "application/octet-stream")
                with open(f, "rb") as fh:
                    return self._send(200, fh.read(), ctype)
            return self._send(404, {"error": "not found"})

        def do_POST(self):
            return self._send(405, {"error": "read only"})
    return H


def serve(args):
    token = os.environ.get("AERAGUARD_QUEST_TOKEN", "")
    if len(token) < 16:
        print(json.dumps({"ok": False, "error": "AERAGUARD_QUEST_TOKEN must be set (16+ characters)"}), flush=True)
        return 2
    os.makedirs(args.data, exist_ok=True)
    _, cert, key = cert_paths(args.data)
    how = "existing"
    if not (os.path.exists(cert) and os.path.exists(key)):
        try:
            cert, key, how = make_cert(args.data)
        except Exception as e:  # noqa: BLE001 - reported to the console
            print(json.dumps({"ok": False, "error": str(e)}), flush=True)
            return 3
    qs = QuestServer(args.web, args.data, token)
    try:
        httpd = ThreadingHTTPServer((args.bind, args.port), make_handler(qs))
    except OSError as e:
        print(json.dumps({"ok": False, "error": "port %d: %s" % (args.port, e)}), flush=True)
        return 4
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.minimum_version = ssl.TLSVersion.TLSv1_2
    ctx.load_cert_chain(cert, key)
    httpd.socket = ctx.wrap_socket(httpd.socket, server_side=True)
    httpd.daemon_threads = True
    print(json.dumps({"ok": True, "port": args.port, "pid": os.getpid(), "addresses": lan_addresses(),
                      "fingerprint": fingerprint(cert), "cert": how}), flush=True)
    try:
        httpd.serve_forever(poll_interval=0.5)
    except KeyboardInterrupt:
        pass
    return 0


def main(argv=None):
    ap = argparse.ArgumentParser(description="AeraGuard Console Quest 3 server")
    sub = ap.add_subparsers(dest="cmd")
    s = sub.add_parser("serve")
    s.add_argument("--web", required=True)
    s.add_argument("--data", required=True)
    s.add_argument("--port", type=int, default=8450)
    s.add_argument("--bind", default="0.0.0.0")
    m = sub.add_parser("make-cert")
    m.add_argument("--data", required=True)
    a = ap.parse_args(argv)
    if a.cmd == "serve":
        return serve(a)
    if a.cmd == "make-cert":
        cert, key, how = make_cert(a.data)
        print(json.dumps({"ok": True, "cert": cert, "fingerprint": fingerprint(cert), "made_with": how}))
        return 0
    ap.print_help()
    return 1


if __name__ == "__main__":
    sys.exit(main())
