"""
tests/mock_services.py -- test double for every external service the suite
calls, so the real HTTP code paths can be exercised end to end offline:

  Isaac Sim Flask API   GET /status /capabilities, POST /scenarios/query,
                        GET /progress/<job>, GET /result/<job>
  Nominatim             GET /search?q=...
  OSRM                  GET /route/v1/driving/<lon,lat;lon,lat>
  Overpass              POST /api/interpreter
  Quest server          POST /set_scenario, GET /scenario

Isaac results come from tools/make_demo_sim_scenarios.py (DEMO data, not
Isaac Sim). Run: python3 tests/mock_services.py <port> <polyline.json>
"""
import json, math, sys, threading, time, uuid, os, re
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit as urlparse, parse_qs

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tools"))
import make_demo_sim_scenarios as demo

PLACES = {
    "judge business school, cambridge, uk": (52.2017, 0.1219),
    "king's cross, london, uk": (51.5308, -0.1238),
    "cambridge, uk": (52.2053, 0.1218),
    "london, uk": (51.5074, -0.1278),
    "edinburgh, uk": (55.9533, -3.1883),
    "moorfield rd cambridge": (52.10182, 0.1608),
    "milton cambridge": (52.24395, 0.16274),
}
COORDS = None
JOBS = {}
QUEST = {"scenario": None}

def line(a, b, n=60):
    return [[a[1] + (b[1] - a[1]) * t / (n - 1) + 0.002 * math.sin(t / 6), a[0] + (b[0] - a[0]) * t / (n - 1)] for t in range(n)]

def hav(a, b):
    r = math.radians
    h = math.sin(r(b[0] - a[0]) / 2) ** 2 + math.cos(r(a[0])) * math.cos(r(b[0])) * math.sin(r(b[1] - a[1]) / 2) ** 2
    return 2 * 6371 * math.asin(math.sqrt(h))

def run_job(job_id, body):
    JOBS[job_id] = {"status": "running", "percent": 10, "message": "Simulating", "log": ["started"]}
    time.sleep(1.5)
    s = demo.run(COORDS, body.get("vehicle", "kia_niro_ev"), body.get("weather", "clear"), body.get("time_of_day", "day"),
                 body.get("origin", "A"), body.get("destination", "B"), seed=hash(body.get("weather")) % 1000)
    JOBS[job_id] = {"status": "complete", "percent": 100, "message": "COMPLETE", "log": ["done"], "scenario": s}

class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def send(self, obj, code=200):
        b = json.dumps(obj).encode()
        self.send_response(code); self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)

    def do_GET(self):
        u = urlparse(self.path); q = parse_qs(u.query); p = u.path
        if p == "/status":
            return self.send({"status": "online", "isaac_sim_ready": True, "isaac_sim_ready_since": "mock", "server_time": time.ctime()})
        if p == "/capabilities":
            return self.send({"status": "ok", "capabilities": {"sensors": {"camera": True, "lidar": True, "imu": True},
                              "physics": {"velocity": True, "acceleration": True},
                              "hardware": {"gpu_name": "MOCK"}, "software": {"isaac_sim_version": "mock", "server_mode": "mock"}}})
        m = re.match(r"^/progress/(\w+)$", p)
        if m:
            j = JOBS.get(m.group(1))
            if not j: return self.send({"error": "not found"}, 404)
            return self.send({k: v for k, v in j.items() if k != "scenario"} | {"job_id": m.group(1)})
        m = re.match(r"^/result/(\w+)$", p)
        if m:
            j = JOBS.get(m.group(1))
            if not j or j["status"] != "complete": return self.send({"error": "not complete"}, 202)
            s = j["scenario"]
            return self.send({"count": 1, "scenarios": [s], "vehicle_config": s["vehicle_config"]})
        if p == "/search":
            name = (q.get("q", [""])[0]).strip().lower()
            if name not in PLACES: return self.send([])
            lat, lon = PLACES[name]
            return self.send([{"lat": str(lat), "lon": str(lon), "display_name": name}])
        m = re.match(r"^/route/v1/driving/([-\d.]+),([-\d.]+);([-\d.]+),([-\d.]+)$", p)
        if m:
            lon1, lat1, lon2, lat2 = map(float, m.groups())
            coords = line((lat1, lon1), (lat2, lon2))
            d = hav((lat1, lon1), (lat2, lon2)) * 1.2 * 1000
            return self.send({"code": "Ok", "routes": [{"distance": d, "duration": d / 16.0,
                                                        "geometry": {"type": "LineString", "coordinates": coords}}]})
        if p == "/scenario":
            return self.send(QUEST["scenario"] or {"error": "none"}, 200 if QUEST["scenario"] else 404)
        return self.send({"error": "unknown " + p}, 404)

    def do_POST(self):
        n = int(self.headers.get("Content-Length", 0)); raw = self.rfile.read(n).decode()
        p = urlparse(self.path).path
        if p == "/scenarios/query":
            body = json.loads(raw); jid = uuid.uuid4().hex[:12]
            JOBS[jid] = {"status": "queued", "percent": 0, "message": "queued", "log": []}
            threading.Thread(target=run_job, args=(jid, body), daemon=True).start()
            return self.send({"job_id": jid, "status": "queued"})
        if p == "/api/interpreter":
            # Chargers every 0.08 deg of latitude between London and Cambridge,
            # whatever the query; power alternates 50 / 150 / unknown.
            els = []
            for i in range(12):
                lat = 51.53 + 0.06 * i; lon = -0.12 + 0.02 * i
                tags = {"name": f"Mock Hub {i + 1}", "operator": "MockCharge"}
                if i % 3 == 0: tags["socket:type2_combo:output"] = "150 kW"
                elif i % 3 == 1: tags["socket:type2_combo:output"] = "50 kW"
                els.append({"type": "node", "id": 1000 + i, "lat": lat, "lon": lon, "tags": tags})
            return self.send({"elements": els})
        if p == "/set_scenario":
            QUEST["scenario"] = json.loads(raw)
            return self.send({"ok": True, "id": QUEST["scenario"].get("id")})
        return self.send({"error": "unknown"}, 404)

if __name__ == "__main__":
    port = int(sys.argv[1]); poly = json.load(open(sys.argv[2]))
    COORDS = [[pt["lng"], pt["lat"]] for pt in poly]
    print("mock services on", port, flush=True)
    ThreadingHTTPServer(("127.0.0.1", port), H).serve_forever()
