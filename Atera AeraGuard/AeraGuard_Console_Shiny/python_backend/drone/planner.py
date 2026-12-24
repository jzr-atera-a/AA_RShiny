"""Path planning for test flights, in the site frame (metres east / north, height above takeoff).

1. Patterns: the flights the M3 self-verification needs (the console's Lab > Flights and the phone's flight plan):
   perimeter orbit, wall crossing (in over a wall to a yard and out), approach and retreat on a radial, lawnmower over
   an area, ladder (same line at rising heights), figure of eight, and the user's own waypoints.
2. A* on a 2 m grid between consecutive waypoints, around no-fly polygons (with heights: a zone is blocked only if
   the flight height is below its top plus clearance) and inside the geofence, with the obstacles inflated by a
   safety margin; then string pulling (keep only the turns that line of sight needs) and corner rounding.
3. Time profile: trapezoidal speed along the path, limited by acceleration and by turn sharpness.
4. Battery budget, as the AV Suite's EV range planner: energy per metre and per second of hover, a reserve, and the
   last point on the path from which a return to the launch point still leaves the reserve.
"""
import heapq
import math

# ---------------------------------------------------------------- geometry


def dist(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def bearing(a, b):
    return (math.degrees(math.atan2(b[0] - a[0], b[1] - a[1])) + 360.0) % 360.0


def move(p, brg, d):
    r = math.radians(brg)
    return (p[0] + d * math.sin(r), p[1] + d * math.cos(r))


def point_in_poly(p, poly):
    inside, j = False, len(poly) - 1
    for i in range(len(poly)):
        ax, ay = poly[i]
        bx, by = poly[j]
        if ((ay > p[1]) != (by > p[1])) and (p[0] < (bx - ax) * (p[1] - ay) / (by - ay) + ax):
            inside = not inside
        j = i
    return inside


def seg_point_dist(p, a, b):
    vx, vy = b[0] - a[0], b[1] - a[1]
    L = vx * vx + vy * vy
    if L == 0:
        return dist(p, a)
    t = max(0.0, min(1.0, ((p[0] - a[0]) * vx + (p[1] - a[1]) * vy) / L))
    return dist(p, (a[0] + t * vx, a[1] + t * vy))


def poly_dist(p, poly):
    """Distance from p to a polygon's edge (0 inside)."""
    if point_in_poly(p, poly):
        return 0.0
    return min(seg_point_dist(p, poly[i], poly[(i + 1) % len(poly)]) for i in range(len(poly)))


def centroid(pts):
    return (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))


def ring(pts):
    """Open polygon (drop a repeated last point)."""
    pts = [tuple(map(float, p[:2])) for p in pts]
    return pts[:-1] if len(pts) > 1 and pts[0] == pts[-1] else pts


def path_length(pts):
    return sum(dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1))


# ---------------------------------------------------------------- site and limits


class Airspace(object):
    """What the drone may use: a geofence polygon (or a circle around the launch point), a ceiling, and no-fly zones
    with heights (buildings, wings, people areas)."""

    def __init__(self, launch, geofence=None, radius_m=120.0, ceiling_m=30.0, floor_m=2.0, no_fly=None, margin_m=4.0,
                 clearance_m=5.0):
        self.launch = (float(launch[0]), float(launch[1]))
        self.geofence = ring(geofence) if geofence else None
        self.radius = float(radius_m)
        self.ceiling = float(ceiling_m)
        self.floor = float(floor_m)
        self.no_fly = [(ring(z["points"]), float(z.get("top_m", 1e9)), z.get("name", "zone")) for z in (no_fly or [])]
        self.margin = float(margin_m)
        self.clearance = float(clearance_m)

    def inside_fence(self, p, margin=0.0):
        if dist(p, self.launch) > self.radius - margin:
            return False
        if self.geofence:
            return point_in_poly(p, self.geofence) and (margin <= 0 or poly_dist_inside(p, self.geofence) >= margin)
        return True

    def blocked(self, p, alt, margin=None):
        m = self.margin if margin is None else margin
        if not self.inside_fence(p, m * 0.5):
            return True
        for poly, top, _ in self.no_fly:
            if alt < top + self.clearance and poly_dist(p, poly) <= m:
                return True
        return False

    def zone_at(self, p, alt):
        for poly, top, name in self.no_fly:
            if alt < top + self.clearance and point_in_poly(p, poly):
                return name
        return None


def poly_dist_inside(p, poly):
    return min(seg_point_dist(p, poly[i], poly[(i + 1) % len(poly)]) for i in range(len(poly)))


# ---------------------------------------------------------------- patterns


def offset_ring(poly, d, n=72):
    """Points about d metres outside a polygon (radial offset from its centroid, fine for convex prison walls)."""
    c = centroid(poly)
    out = []
    for i in range(n):
        b = 360.0 * i / n
        # farthest edge crossing along the ray, then d beyond it
        r_edge = 0.0
        far = move(c, b, 5000)
        for k in range(len(poly)):
            a, e = poly[k], poly[(k + 1) % len(poly)]
            t = _ray_seg(c, far, a, e)
            if t is not None:
                r_edge = max(r_edge, t * 5000)
        out.append(move(c, b, r_edge + d))
    return out


def _ray_seg(p, q, a, b):
    rx, ry, sx, sy = q[0] - p[0], q[1] - p[1], b[0] - a[0], b[1] - a[1]
    den = rx * sy - ry * sx
    if abs(den) < 1e-12:
        return None
    qpx, qpy = a[0] - p[0], a[1] - p[1]
    t = (qpx * sy - qpy * sx) / den
    u = (qpx * ry - qpy * rx) / den
    return t if 0 <= t <= 1 and 0 <= u <= 1 else None


def pattern(kind, site, launch, alt=15.0, **kw):
    """Waypoints [(x, y, alt)] for a named test pattern. site: dict with 'walls' [{points}], 'yards', 'wings'."""
    wall = ring(site["walls"][0]["points"])
    c = centroid(wall)
    launch = (float(launch[0]), float(launch[1]))
    if kind == "orbit":
        off = float(kw.get("offset_m", 25))
        laps = int(kw.get("laps", 1))
        pts = offset_ring(wall, off, n=int(kw.get("points", 24)))
        # start at the ring point nearest the launch, go round clockwise
        i0 = min(range(len(pts)), key=lambda i: dist(pts[i], launch))
        seq = [pts[(i0 + k) % len(pts)] for k in range(len(pts) * laps + 1)]
        return [(launch[0], launch[1], alt)] + [(p[0], p[1], alt) for p in seq] + [(launch[0], launch[1], alt)]
    if kind == "crossing":
        target = kw.get("target")
        if target is None:
            yards = site.get("yards") or site.get("wings") or []
            target = centroid(ring(yards[0]["points"])) if yards else c
        outside = move(target, bearing(target, launch), dist(target, launch) * 0.5)
        hold = (target[0], target[1], max(alt - 5, 8))
        return [(launch[0], launch[1], alt), (outside[0], outside[1], alt), (target[0], target[1], alt), hold,
                (target[0], target[1], alt), (outside[0], outside[1], alt), (launch[0], launch[1], alt)]
    if kind == "radial":
        brg = float(kw.get("bearing_deg", bearing(c, launch)))
        r_out, r_in = float(kw.get("far_m", 150)), float(kw.get("near_m", 60))
        far, near = move(c, brg, r_out), move(c, brg, r_in)
        return [(launch[0], launch[1], alt), (far[0], far[1], alt), (near[0], near[1], alt), (far[0], far[1], alt),
                (launch[0], launch[1], alt)]
    if kind == "lawnmower":
        area = ring(kw.get("area") or wall)
        xs, ys = [p[0] for p in area], [p[1] for p in area]
        sp = float(kw.get("spacing_m", 20))
        pts, flip, y = [], False, min(ys)
        while y <= max(ys) + 1e-6:
            row = [(min(xs), y), (max(xs), y)]
            pts += row[::-1] if flip else row
            flip, y = not flip, y + sp
        return [(launch[0], launch[1], alt)] + [(p[0], p[1], alt) for p in pts] + [(launch[0], launch[1], alt)]
    if kind == "ladder":
        a = kw.get("a") or move(c, bearing(c, launch), 80)
        b = kw.get("b") or move(c, (bearing(c, launch) + 90) % 360, 80)
        hs = kw.get("heights") or [8, 15, 22, 30]
        pts = [(launch[0], launch[1], hs[0])]
        for i, h in enumerate(hs):
            p, q = (a, b) if i % 2 == 0 else (b, a)
            pts += [(p[0], p[1], h), (q[0], q[1], h)]
        return pts + [(launch[0], launch[1], hs[-1])]
    if kind == "figure8":
        r = float(kw.get("radius_m", 25))
        ctr = kw.get("centre") or move(launch, bearing(launch, c), r * 2 + 10)
        brg = bearing(launch, c)
        c1, c2 = move(ctr, (brg + 90) % 360, r), move(ctr, (brg - 90) % 360, r)
        pts = []
        for k in range(25):
            a = 360.0 * k / 24
            pts.append(move(c1, (brg - 90 + a) % 360, r))
        for k in range(25):
            a = 360.0 * k / 24
            pts.append(move(c2, (brg + 90 - a) % 360, r))
        return [(launch[0], launch[1], alt)] + [(p[0], p[1], alt) for p in pts] + [(launch[0], launch[1], alt)]
    if kind == "waypoints":
        wps = kw.get("waypoints") or []
        return [(launch[0], launch[1], alt)] + [(float(w[0]), float(w[1]), float(w[2]) if len(w) > 2 else alt) for w in wps] + \
            [(launch[0], launch[1], alt)]
    raise ValueError("unknown pattern %s" % kind)


PATTERNS = {
    "orbit": "Perimeter orbit: a ring outside the wall, every camera sees it from the side",
    "crossing": "Wall crossing: in over the wall to a yard, hover, and out (the alert test)",
    "radial": "Approach and retreat on a line towards the centre (detection range)",
    "lawnmower": "Lawnmower over the site (coverage)",
    "ladder": "Ladder: the same line at rising heights (elevation)",
    "figure8": "Figure of eight near the launch point (tracker continuity)",
    "waypoints": "Your own waypoints",
}


# ---------------------------------------------------------------- A* between waypoints


def astar(air, a, b, alt, cell=2.0, max_nodes=200000):
    """Grid A* from a to b at height alt. Returns a list of points (a and b included) or None if no way."""
    if not air.blocked(a, alt, 0.0) and not air.blocked(b, alt, 0.0) and segment_free(air, a, b, alt):
        return [a, b]
    xs = [a[0], b[0], air.launch[0] - air.radius, air.launch[0] + air.radius]
    ys = [a[1], b[1], air.launch[1] - air.radius, air.launch[1] + air.radius]
    if air.geofence:
        xs += [p[0] for p in air.geofence]
        ys += [p[1] for p in air.geofence]
    x0, y0 = min(xs) - 2 * cell, min(ys) - 2 * cell
    nx, ny = int((max(xs) - x0) / cell) + 3, int((max(ys) - y0) / cell) + 3

    def to_c(p):
        return int(round((p[0] - x0) / cell)), int(round((p[1] - y0) / cell))

    def to_p(c):
        return (x0 + c[0] * cell, y0 + c[1] * cell)

    cache = {}

    def free(c):
        if c not in cache:
            cache[c] = 0 <= c[0] < nx and 0 <= c[1] < ny and not air.blocked(to_p(c), alt)
        return cache[c]

    s, g = to_c(a), to_c(b)
    cache[s] = cache[g] = True
    openq = [(0.0, 0.0, s)]
    came, gs = {s: None}, {s: 0.0}
    steps = [(1, 0, 1.0), (-1, 0, 1.0), (0, 1, 1.0), (0, -1, 1.0), (1, 1, 1.4142), (1, -1, 1.4142), (-1, 1, 1.4142), (-1, -1, 1.4142)]
    n = 0
    while openq and n < max_nodes:
        _, gc, cur = heapq.heappop(openq)
        n += 1
        if cur == g:
            out = []
            while cur is not None:
                out.append(to_p(cur))
                cur = came[cur]
            out = out[::-1]
            out[0], out[-1] = a, b
            return out
        if gc > gs.get(cur, float("inf")):
            continue
        for dx, dy, w in steps:
            nb = (cur[0] + dx, cur[1] + dy)
            if not free(nb):
                continue
            ng = gc + w * cell
            if ng < gs.get(nb, float("inf")):
                gs[nb] = ng
                came[nb] = cur
                h = max(abs(nb[0] - g[0]), abs(nb[1] - g[1])) + 0.4142 * min(abs(nb[0] - g[0]), abs(nb[1] - g[1]))
                heapq.heappush(openq, (ng + h * cell, ng, nb))
    return None


def segment_free(air, a, b, alt, step=1.0):
    d = dist(a, b)
    n = max(1, int(d / step))
    for i in range(n + 1):
        t = i / float(n)
        if air.blocked((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t), alt):
            return False
    return True


def string_pull(air, pts, alt):
    """Keeps only the corners that line of sight needs."""
    if len(pts) <= 2:
        return pts
    out, i = [pts[0]], 0
    while i < len(pts) - 1:
        j = len(pts) - 1
        while j > i + 1 and not segment_free(air, pts[i], pts[j], alt):
            j -= 1
        out.append(pts[j])
        i = j
    return out


def round_corners(pts, r=4.0, n=4):
    """Replaces each sharp corner with a short arc-like chain so the drone does not stop dead at every turn."""
    if len(pts) < 3:
        return pts
    out = [pts[0]]
    for i in range(1, len(pts) - 1):
        a, b, c = pts[i - 1], pts[i], pts[i + 1]
        d1, d2 = dist(a, b), dist(b, c)
        rr = min(r, d1 / 2.5, d2 / 2.5)
        if rr < 0.5:
            out.append(b)
            continue
        p = (b[0] + (a[0] - b[0]) * rr / d1, b[1] + (a[1] - b[1]) * rr / d1)
        q = (b[0] + (c[0] - b[0]) * rr / d2, b[1] + (c[1] - b[1]) * rr / d2)
        for k in range(n + 1):       # quadratic Bezier p-b-q
            t = k / float(n)
            out.append(((1 - t) ** 2 * p[0] + 2 * (1 - t) * t * b[0] + t * t * q[0], (1 - t) ** 2 * p[1] + 2 * (1 - t) * t * b[1] + t * t * q[1]))
    out.append(pts[-1])
    return out


# ---------------------------------------------------------------- full plan


def plan(waypoints, air, speed_ms=3.0, accel_ms2=1.0, lat_acc_ms2=1.5, hover_s=None, energy=None, battery_pct=100.0,
         reserve_pct=30.0, cell=2.0, corner_m=4.0):
    """waypoints [(x, y, alt)]. Returns a dict: samples (t, x, y, alt, v, wp), legs, summary, problems."""
    energy = dict({"pct_per_s_hover": 0.105, "pct_per_m": 0.018, "pct_per_m_climb": 0.06}, **(energy or {}))
    problems, warnings = [], []
    pts3 = []
    for i, w in enumerate(waypoints):
        x, y, z = float(w[0]), float(w[1]), float(w[2])
        if z > air.ceiling:
            warnings.append("Waypoint %d at %.0f m is above the %.0f m ceiling: lowered" % (i, z, air.ceiling))
            z = air.ceiling
        if z < air.floor:
            z = air.floor
        if not air.inside_fence((x, y)):
            problems.append("Waypoint %d (%.0f E, %.0f N) is outside the geofence" % (i, x, y))
        zone = air.zone_at((x, y), z)
        if zone:
            problems.append("Waypoint %d is inside the no-fly zone '%s' at %.0f m" % (i, zone, z))
        pts3.append((x, y, z))
    if problems:
        return {"ok": False, "problems": problems, "warnings": warnings, "samples": [], "path": [], "summary": {}}
    path, wp_index = [], []
    for i in range(len(pts3) - 1):
        a, b = pts3[i], pts3[i + 1]
        z = max(a[2], b[2])            # fly a leg at the higher of its two ends
        seg = astar(air, a[:2], b[:2], z, cell=cell)
        if seg is None:
            return {"ok": False, "problems": ["No way from waypoint %d to %d around the no-fly zones inside the geofence" % (i, i + 1)],
                    "warnings": warnings, "samples": [], "path": [], "summary": {}}
        seg = round_corners(string_pull(air, seg, z), corner_m) if len(seg) > 2 else seg
        if not path:
            path.append((seg[0][0], seg[0][1], a[2]))
            wp_index.append(0)
        n = len(seg) - 1
        for k, p in enumerate(seg[1:], start=1):
            frac = k / float(n)
            path.append((p[0], p[1], a[2] + (b[2] - a[2]) * min(1.0, frac * 2) if k < n else b[2]))
        wp_index.append(len(path) - 1)
    samples = time_profile(path, speed_ms, accel_ms2, lat_acc_ms2, wp_index, hover_s or {})
    # battery
    T = samples[-1]["t"] if samples else 0.0
    L3 = 0.0
    climb = 0.0
    for i in range(len(path) - 1):
        L3 += dist(path[i], path[i + 1])
        climb += max(0.0, path[i + 1][2] - path[i][2])
    used = T * energy["pct_per_s_hover"] + L3 * energy["pct_per_m"] + climb * energy["pct_per_m_climb"] + 3.0   # + takeoff/landing
    end = battery_pct - used
    # last point from which a straight return still keeps the reserve (EV planner's "range")
    turn_back = None
    acc = 3.0
    for i, s in enumerate(samples):
        if i:
            p, q = samples[i - 1], s
            acc += (q["t"] - p["t"]) * energy["pct_per_s_hover"] + dist((p["x"], p["y"]), (q["x"], q["y"])) * energy["pct_per_m"] + \
                max(0.0, q["alt"] - p["alt"]) * energy["pct_per_m_climb"]
        back = dist((s["x"], s["y"]), air.launch)
        ret = back * energy["pct_per_m"] + back / max(0.5, speed_ms) * energy["pct_per_s_hover"]
        if battery_pct - acc - ret >= reserve_pct:
            turn_back = i
    far = max([dist((s["x"], s["y"]), air.launch) for s in samples] or [0.0])
    if end < reserve_pct:
        problems.append("Battery: the flight needs about %.0f %% and would land with %.0f %%, under the %.0f %% reserve. "
                        "Shorten it, or the drone turns back at sample %s." % (used, end, reserve_pct, turn_back))
    if far > 100:
        warnings.append("The path goes %.0f m from the launch point: Tello Wi-Fi is reliable to about 100 m in the open." % far)
    summary = {"waypoints": len(pts3), "path_points": len(path), "length_m": round(L3, 1), "duration_s": round(T, 1),
               "max_alt_m": round(max(p[2] for p in path), 1), "max_range_m": round(far, 1), "battery_used_pct": round(used, 1),
               "battery_end_pct": round(end, 1), "reserve_pct": reserve_pct, "turn_back_sample": turn_back,
               "speed_ms": speed_ms}
    return {"ok": not problems, "problems": problems, "warnings": warnings, "path": [list(p) for p in path], "samples": samples,
            "summary": summary, "waypoints": [list(w) for w in pts3]}


def time_profile(path, vmax, amax, alat, wp_index, hover_s):
    """Trapezoidal speed with a cap at each corner (v = sqrt(a_lat * r)) and stops at waypoints that hover."""
    n = len(path)
    if n == 0:
        return []
    cap = [vmax] * n
    cap[0] = cap[-1] = 0.0
    wp_set = {idx: i for i, idx in enumerate(wp_index)}
    for i in range(1, n - 1):
        a, b, c = path[i - 1], path[i], path[i + 1]
        d1, d2 = dist(a, b), dist(b, c)
        if d1 < 1e-6 or d2 < 1e-6:
            continue
        h1, h2 = bearing(a, b), bearing(b, c)
        turn = abs((h2 - h1 + 540) % 360 - 180)
        if turn > 2:
            r = min(d1, d2) / (2 * math.sin(math.radians(turn) / 2) + 1e-9)
            cap[i] = min(cap[i], math.sqrt(alat * max(r, 0.1)))
        if i in wp_set and hover_s.get(str(wp_set[i]), hover_s.get(wp_set[i], 0)) > 0:
            cap[i] = 0.0
    seg = [math.sqrt(dist(path[i], path[i + 1]) ** 2 + (path[i + 1][2] - path[i][2]) ** 2) for i in range(n - 1)]
    v = cap[:]
    for i in range(1, n):                      # forward: accelerate
        v[i] = min(v[i], math.sqrt(v[i - 1] ** 2 + 2 * amax * seg[i - 1]))
    for i in range(n - 2, -1, -1):             # backward: brake
        v[i] = min(v[i], math.sqrt(v[i + 1] ** 2 + 2 * amax * seg[i]))
    out, t = [], 0.0
    for i in range(n):
        if i:
            t += seg_time(seg[i - 1], v[i - 1], v[i], vmax, amax)
        out.append({"t": round(t, 2), "x": round(path[i][0], 2), "y": round(path[i][1], 2), "alt": round(path[i][2], 2),
                    "v": round(v[i], 2), "wp": wp_set.get(i)})
        if i in wp_set:
            hs = hover_s.get(str(wp_set[i]), hover_s.get(wp_set[i], 0))
            if hs:
                t += float(hs)
                out.append(dict(out[-1], t=round(t, 2), wp=None, hover=True))
    return out


def seg_time(d, v0, v1, vmax, a):
    """Time to cover d metres starting at v0 and ending at v1 with acceleration a and top speed vmax."""
    v0, v1 = max(v0, 0.0), max(v1, 0.0)
    if d <= 0:
        return 0.0
    vp = math.sqrt(max(0.0, (2 * a * d + v0 * v0 + v1 * v1) / 2.0))   # peak if it never cruises
    if vp <= vmax:
        return max((vp - v0) / a + (vp - v1) / a, d / max(vp, 0.25))
    d_acc = (vmax * vmax - v0 * v0) / (2 * a)
    d_dec = (vmax * vmax - v1 * v1) / (2 * a)
    return (vmax - v0) / a + (vmax - v1) / a + max(0.0, d - d_acc - d_dec) / vmax


def speed_at(samples, cum, j, t, vmax, a):
    """Planned speed at fraction t of segment j: the trapezoid between the two corner speeds, capped by vmax."""
    if j >= len(samples) - 1:
        return 0.0
    L = cum[j + 1] - cum[j]
    sa, sb = t * L, (1 - t) * L
    va, vb = samples[j]["v"], samples[j + 1]["v"]
    return min(vmax, math.sqrt(va * va + 2 * a * sa), math.sqrt(vb * vb + 2 * a * sb))


def densify(path, step=1.0):
    out = [tuple(path[0])]
    for i in range(len(path) - 1):
        a, b = path[i], path[i + 1]
        d = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2 + (b[2] - a[2]) ** 2)
        k = max(1, int(d / step))
        for j in range(1, k + 1):
            t = j / float(k)
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t))
    return out
