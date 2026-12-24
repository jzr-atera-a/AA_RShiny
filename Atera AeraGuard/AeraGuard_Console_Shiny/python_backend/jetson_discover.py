"""Finds AeraGuard Jetson nodes on the local network (standard library only).

Two ways at once, for --seconds (default 4):
  1. listens for the node's UDP beacon (port 8445) - instant, but some Wi-Fi access points block broadcasts;
  2. scans this computer's /24 networks (or --hosts / --subnet) for the hub port (8444) with 64 threads, then for
     each open port: TLS handshake to read the certificate fingerprint, and GET /health with no token - an AeraGuard
     node answers 401 with its own error text, so other services on 8444 are not mistaken for one.
No token is ever sent. Prints one JSON object: {"nodes": [...], "subnets": [...], "notes": [...]}.
"""
import argparse
import concurrent.futures as cf
import hashlib
import ipaddress
import json
import socket
import ssl
import subprocess
import threading
import time
import sys
# 1.9.1: always talk UTF-8 to the console (Windows pipes default to the ANSI code page)
for _s in (sys.stdout, sys.stderr):
    try:
        _s.reconfigure(encoding="utf-8", errors="replace")
    except (AttributeError, ValueError):
        pass


def local_ipv4():
    ips = set()
    try:  # primary interface: no packet is sent by connecting a UDP socket
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("10.255.255.255", 1))
        ips.add(s.getsockname()[0])
        s.close()
    except OSError:
        pass
    try:
        out = subprocess.run(["ip", "-4", "-o", "addr"], capture_output=True, text=True, timeout=3).stdout
        for line in out.splitlines():
            parts = line.split()
            if "inet" in parts:
                ips.add(parts[parts.index("inet") + 1].split("/")[0])
    except Exception:
        pass
    try:
        for info in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET):
            ips.add(info[4][0])
    except Exception:
        pass
    return sorted(ip for ip in ips if not ip.startswith("127.") and not ip.startswith("169.254."))


def listen_beacons(port, seconds, found):
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    try:
        s.bind(("", port))
    except OSError as e:
        found["_beacon_error"] = str(e)
        return
    s.settimeout(0.3)
    end = time.time() + seconds
    while time.time() < end:
        try:
            data, addr = s.recvfrom(8192)
        except socket.timeout:
            continue
        try:
            b = json.loads(data.decode("utf-8"))
        except ValueError:
            continue
        if b.get("aeraguard") != "jetson-node":
            continue
        key = "%s:%s" % (addr[0], b.get("port", 8444))
        found.setdefault(key, {"ip": addr[0], "port": int(b.get("port", 8444))})
        found[key]["beacon"] = {k: b.get(k) for k in ("node_id", "name", "version", "site", "board", "mode", "tls", "cert_sha256")}
    s.close()


def port_open(ip, port, timeout):
    try:
        with socket.create_connection((ip, port), timeout=timeout):
            return True
    except OSError:
        return False


def probe(ip, port, timeout=3.0):
    """Certificate fingerprint and an unauthenticated /health. Never sends a token."""
    r = {"ip": ip, "port": port}
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    ctx.check_hostname = False
    ctx.verify_mode = ssl.CERT_NONE   # we only read the certificate here; the console pins it after the user confirms
    try:
        with socket.create_connection((ip, port), timeout=timeout) as raw:
            with ctx.wrap_socket(raw, server_hostname=ip) as tls:
                der = tls.getpeercert(binary_form=True)
                r["cert_sha256"] = hashlib.sha256(der).hexdigest()
                tls.sendall(("GET /health HTTP/1.1\r\nHost: %s\r\nConnection: close\r\n\r\n" % ip).encode())
                data = b""
                tls.settimeout(timeout)
                while len(data) < 4096:
                    chunk = tls.recv(4096)
                    if not chunk:
                        break
                    data += chunk
        r["tls"] = True
    except ssl.SSLError:
        r["tls"] = False
        try:
            with socket.create_connection((ip, port), timeout=timeout) as raw:
                raw.sendall(("GET /health HTTP/1.1\r\nHost: %s\r\nConnection: close\r\n\r\n" % ip).encode())
                raw.settimeout(timeout)
                data = raw.recv(4096)
        except OSError as e:
            r["error"] = str(e)
            return r
    except OSError as e:
        r["error"] = str(e)
        return r
    head = data.split(b"\r\n", 1)[0].decode("latin-1", "replace")
    r["health_status_line"] = head
    r["aeraguard"] = b"X-Atera-Token" in data
    return r


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=8444)
    ap.add_argument("--beacon-port", type=int, default=8445)
    ap.add_argument("--seconds", type=float, default=4.0)
    ap.add_argument("--subnet", action="append", help="e.g. 192.168.1.0/24 (default: this computer's /24 networks)")
    ap.add_argument("--hosts", help="comma-separated addresses to check instead of scanning")
    ap.add_argument("--no-scan", action="store_true")
    a = ap.parse_args()
    notes = []
    found = {}
    t = threading.Thread(target=listen_beacons, args=(a.beacon_port, a.seconds, found), daemon=True)
    t.start()
    hosts = []
    subnets = []
    if a.hosts:
        hosts = [h.strip() for h in a.hosts.split(",") if h.strip()]
    elif not a.no_scan:
        subnets = a.subnet or sorted(set(str(ipaddress.ip_network(ip + "/24", strict=False)) for ip in local_ipv4()))
        for sn in subnets:
            net = ipaddress.ip_network(sn, strict=False)
            if net.num_addresses > 1024:
                notes.append("%s is larger than /22; only the first 1024 addresses were scanned" % sn)
            hosts += [str(h) for h in list(net.hosts())[:1024]]
        if not subnets:
            notes.append("No local IPv4 network found: is this computer on the Wi-Fi?")
    open_hosts = []
    if hosts:
        with cf.ThreadPoolExecutor(64) as ex:
            for h, ok in zip(hosts, ex.map(lambda h: port_open(h, a.port, 0.35), hosts)):
                if ok:
                    open_hosts.append(h)
    t.join()
    if "_beacon_error" in found:
        notes.append("Beacon listener: %s (scan still ran)" % found.pop("_beacon_error"))
    for h in open_hosts:
        found.setdefault("%s:%d" % (h, a.port), {"ip": h, "port": a.port})
    nodes = []
    for key, n in sorted(found.items()):
        p = probe(n["ip"], n["port"])
        p.update({k: v for k, v in n.items() if k == "beacon"})
        p["found_by"] = ("beacon+scan" if n.get("beacon") and n["ip"] in open_hosts else "beacon" if n.get("beacon") else "scan")
        if p.get("beacon") and p.get("cert_sha256") and p["beacon"].get("cert_sha256") and p["beacon"]["cert_sha256"] != p["cert_sha256"]:
            p["warning"] = "The certificate served differs from the one the beacon announced: do not trust it until checked."
        nodes.append(p)
    print(json.dumps({"nodes": nodes, "subnets": subnets, "hosts_checked": len(hosts), "notes": notes}))


if __name__ == "__main__":
    main()
