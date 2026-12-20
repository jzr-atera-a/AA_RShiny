"""
tools/make_demo_sim_scenarios.py

Builds DEMO Isaac Sim scenario results, in exactly the JSON shape the
Isaac Sim persistent server writes (isaac_sim/isaac_sim_persistent_server.py,
run_job -> "scenario"), WITHOUT Isaac Sim.

What is the same as the real server:
  * camera / LiDAR / IMU models, av_readiness(), compute_physics() formulas,
    road_type() / speed_limit() / sample_points(), result layout
What is different:
  * vehicle motion: a first-order speed model stands in for the PhysX
    DynamicCuboid step (the real server needs Isaac Sim + an NVIDIA GPU)
  * route: a real road polyline (Cambridge CB22 4PS -> Milton CB24 6DF, from
    the CAV demo bundle) instead of a live OSRM request
Every output is tagged metadata.simulation_engine = "DEMO ..." so it can't be
mistaken for a real Isaac Sim run.

Usage: python3 tools/make_demo_sim_scenarios.py <polyline.json> <out_dir>
"""
import json, math, os, random, sys

VEHICLES = {
    "kia_niro_ev": {"name": "Kia Niro EV (2023-2025)", "mass_kg": 1739, "power_kw": 150, "battery_kwh": 64.8,
                    "max_speed_kmh": 167, "length_m": 4.42, "width_m": 1.82, "height_m": 1.57, "wheelbase_m": 2.72,
                    "drag_coefficient": 0.29, "frontal_area_m2": 2.58, "wheel_radius_m": 0.335, "cog_height_m": 0.55,
                    "spring_k": 28000, "damper_c": 2800, "tire_mu_dry": 1.05, "tire_mu_wet": 0.72, "tire_mu_ice": 0.25},
    "renault_etech_t": {"name": "Renault E-Tech T 42-tonne HGV", "mass_kg": 8500, "mass_loaded_kg": 42000,
                        "power_kw": 490, "battery_kwh": 540, "max_speed_kmh": 90, "length_m": 11.0, "width_m": 2.5,
                        "height_m": 3.8, "wheelbase_m": 6.0, "drag_coefficient": 0.42, "frontal_area_m2": 8.5,
                        "wheel_radius_m": 0.55, "cog_height_m": 1.45, "spring_k": 280000, "damper_c": 18000,
                        "tire_mu_dry": 0.85, "tire_mu_wet": 0.60, "tire_mu_ice": 0.20},
}

# ---- copied from isaac_sim_persistent_server.py --------------------------------
def camera(weather, tod, rq):
    wd = {"clear": 0, "light_rain": -1.5, "heavy_rain": -3.5, "fog": -4.5, "snow": -5.0}
    td = {"day": 0, "dusk": -1.2, "night": -2.5}
    s = rq + wd.get(weather, 0) + td.get(tod, 0) + random.uniform(-0.3, 0.3)
    return {"lane_visibility": round(max(0.0, min(10.0, s)), 2),
            "sign_confidence": round(max(0.0, min(1.0, 0.97 + wd.get(weather, 0) * 0.04 + random.uniform(-0.03, 0.03))), 3),
            "object_detection_conf": round(max(0.0, min(1.0, 0.93 + wd.get(weather, 0) * 0.03 + random.uniform(-0.02, 0.02))), 3)}

def lidar(weather, rtype):
    base = {"motorway": 850, "a_road": 750, "urban": 640}.get(rtype, 750)
    factor = {"clear": 1.0, "light_rain": 0.86, "heavy_rain": 0.64, "fog": 0.48, "snow": 0.42}.get(weather, 1.0)
    density = base * factor + random.uniform(-40, 40)
    return {"point_density": round(density, 1),
            "detection_confidence": round(max(0.0, min(1.0, min(0.96, density / 1000) + random.uniform(-0.04, 0.04))), 3),
            "effective_range_m": round(max(20, 120 * factor + random.uniform(-5, 5)), 1)}

def imu(accel, av):
    return {"accel_x": round(accel[0] + random.gauss(0, 0.01), 4), "accel_y": round(accel[1] + random.gauss(0, 0.01), 4),
            "accel_z": round(accel[2] + random.gauss(0, 0.01) + 9.81, 4), "gyro_x": round(av[0] + random.gauss(0, 0.001), 5),
            "gyro_y": round(av[1] + random.gauss(0, 0.001), 5), "gyro_z": round(av[2] + random.gauss(0, 0.001), 5)}

def av_readiness(cam, lid):
    lv = cam.get("lane_visibility", 5.0) if cam else 5.0
    ld = lid.get("point_density", 500) if lid else 500
    cc = cam.get("sign_confidence", 0.5) if cam else 0.5
    lc = lid.get("detection_confidence", 0.5) if lid else 0.5
    s = ((lv / 10) * 0.3 + (ld / 1000) * 0.3 + cc * 0.2 + lc * 0.2) * 10
    s = max(0.0, min(10.0, s + random.uniform(-0.1, 0.1)))
    return round(s, 2), ("GREEN" if s >= 7.5 else "AMBER" if s >= 5.0 else "RED")

def road_type(idx, total):
    p = idx / max(total - 1, 1)
    return "urban" if p < 0.12 or p > 0.88 else "motorway" if 0.25 <= p <= 0.75 else "a_road"

def speed_limit(rtype, vname):
    hgv = "HGV" in vname
    return {"motorway": 85 if hgv else 112, "a_road": 60 if hgv else 90, "urban": 48 if hgv else 50}.get(rtype, 80)

def sample_points(coords, interval_km):
    sampled = [coords[0]]; acc = 0.0
    for i in range(1, len(coords)):
        lon1, lat1 = coords[i - 1]; lon2, lat2 = coords[i]
        dlat = math.radians(lat2 - lat1); dlon = math.radians(lon2 - lon1)
        a = math.sin(dlat / 2) ** 2 + math.cos(math.radians(lat1)) * math.cos(math.radians(lat2)) * math.sin(dlon / 2) ** 2
        acc += 6371 * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))
        if acc >= interval_km:
            sampled.append(coords[i]); acc = 0.0
    if sampled[-1] != coords[-1]: sampled.append(coords[-1])
    return sampled

def physics(cfg, mass, lv, av, spd, prev, weather, dt):
    accel = [(lv[i] - prev[i]) / dt for i in range(3)]
    mu = cfg["tire_mu_wet"] if weather in ["light_rain", "heavy_rain"] else cfg["tire_mu_ice"] if weather in ["ice", "snow"] else cfg["tire_mu_dry"]
    drag = 0.5 * 1.225 * cfg["drag_coefficient"] * cfg["frontal_area_m2"] * spd ** 2
    wr = cfg["wheel_radius_m"]; nfw = mass * 9.81 / 4; bf = max(0, -accel[0]) * mass
    return accel, {
        "linear_velocity_ms": [round(v, 4) for v in lv], "speed_ms": round(spd, 3), "speed_kmh": round(spd * 3.6, 2),
        "acceleration_ms2": [round(a, 4) for a in accel], "acceleration_g": round(math.sqrt(sum(a * a for a in accel)) / 9.81, 4),
        "longitudinal_accel_ms2": round(accel[0], 4), "lateral_accel_ms2": round(accel[1], 4),
        "momentum_magnitude": round(spd * mass, 2),
        "aerodynamic_drag_N": round(drag, 1), "aero_drag_power_kW": round(drag * spd / 1000, 3),
        "drag_coefficient": cfg["drag_coefficient"], "frontal_area_m2": cfg["frontal_area_m2"],
        "tire_friction_coeff": round(mu, 3), "max_friction_force_N": round(mu * nfw, 1), "normal_force_per_wheel_N": round(nfw, 1),
        "suspension_static_deflection_m": round(nfw / cfg["spring_k"], 4), "spring_rate_Nm": cfg["spring_k"], "damper_rate_Nsm": cfg["damper_c"],
        "braking_force_N": round(bf, 1), "max_braking_force_N": round(cfg["tire_mu_dry"] * mass * 9.81, 1),
        "wheel_speed_rpm": round((spd / wr) * 60 / (2 * math.pi), 1),
        "tractive_force_N": round(min(cfg["power_kw"] * 1000 / max(spd, 0.1), mass * 9.81), 1),
        "power_demand_kW": round(cfg["power_kw"] * min(1.0, spd / (cfg["max_speed_kmh"] / 3.6)), 1),
    }

# ---- demo run --------------------------------------------------------------------
def run(coords, vtype, weather, tod, origin, dest, interval=0.5, seed=0):
    random.seed(seed)
    vcfg = VEHICLES[vtype]; loaded = vtype == "renault_etech_t"
    mass = vcfg.get("mass_loaded_kg", vcfg["mass_kg"]) if loaded else vcfg["mass_kg"]
    sampled = sample_points(coords, interval)
    spd = 0.0; prev = [0.0, 0.0, 0.0]; traj = []
    dist_km = sum(
        6371 * 2 * math.asin(math.sqrt(math.sin(math.radians(b[1] - a[1]) / 2) ** 2 + math.cos(math.radians(a[1])) * math.cos(math.radians(b[1])) * math.sin(math.radians(b[0] - a[0]) / 2) ** 2))
        for a, b in zip(coords[:-1], coords[1:]))
    dt = 0.25
    for idx, (lon, lat) in enumerate(sampled):
        rtype = road_type(idx, len(sampled)); slimit = speed_limit(rtype, vcfg["name"])
        target = slimit * random.uniform(0.88, 0.99) / 3.6
        # Stand-in for PhysX step_to_speed(): first-order approach to target.
        spd = spd + (target - spd) * (0.55 if vtype == "kia_niro_ev" else 0.35)
        lv = [spd, 0.0, 0.0]; av = [0.0, 0.0, random.uniform(-0.02, 0.02)]
        rq = {"motorway": 8.8, "a_road": 7.4, "urban": 6.2}.get(rtype, 7.0) + random.uniform(-0.4, 0.4)
        cam = camera(weather, tod, rq); lid = lidar(weather, rtype)
        accel, phys = physics(vcfg, mass, lv, av, spd, prev, weather, dt)
        prev = lv[:]
        score, status = av_readiness(cam, lid)
        traj.append({"lat": lat, "lon": lon, "speed_kmh": round(spd * 3.6, 2), "speed_ms": round(spd, 3),
                     "timestamp_s": idx * max(1, int(interval * 3600 / max(target * 3.6, 1))),
                     "road_type": rtype, "speed_limit_kmh": slimit, "av_readiness_score": score, "av_readiness_status": status,
                     "quality_score": round(rq / 10, 3),
                     "sensor_confidence": round((cam["sign_confidence"] + lid["detection_confidence"]) / 2, 3),
                     "camera": cam, "lidar": lid, "imu": imu(accel, av), "physics": phys})
    mean_av = round(sum(t["av_readiness_score"] for t in traj) / len(traj), 2)
    return {
        "scenario_id": f"{origin}_{dest}_{weather}_{tod}_{vtype}".replace(" ", "_").replace(",", ""),
        "route": f"{origin} to {dest}", "vehicle": vcfg["name"],
        "vehicle_config": {**vcfg, "mass_used_kg": mass, "loaded": loaded},
        "road_type": "mixed", "av_readiness": "GREEN" if mean_av >= 7.5 else "AMBER" if mean_av >= 5.0 else "RED",
        "av_score_mean": mean_av, "quality_score": round(sum(t["quality_score"] for t in traj) / len(traj), 3),
        "traffic_condition": "moderate", "weather_condition": weather, "time_of_day": tod,
        "trajectories": traj, "infrastructure": [], "incidents": [],
        "metadata": {"origin": origin, "destination": dest, "distance_km": round(dist_km, 2),
                     "duration_min": round(dist_km / 55 * 60, 1), "total_osrm_waypoints": len(coords),
                     "sampled_points": len(sampled), "sampling_interval_km": interval,
                     "simulation_engine": "DEMO - generated without Isaac Sim (tools/make_demo_sim_scenarios.py)",
                     "coordinate_source": "Real road polyline from the CAV demo bundle",
                     "physics_engine": "DEMO first-order speed model (not PhysX)"},
    }

if __name__ == "__main__":
    poly = json.load(open(sys.argv[1])); out = sys.argv[2]; os.makedirs(out, exist_ok=True)
    coords = [[p["lng"], p["lat"]] for p in poly]
    runs = [("kia_niro_ev", "clear", "day", 1), ("kia_niro_ev", "fog", "day", 2),
            ("renault_etech_t", "light_rain", "dusk", 3), ("renault_etech_t", "clear", "night", 4)]
    for vtype, w, tod, seed in runs:
        s = run(coords, vtype, w, tod, "Moorfield Rd Cambridge", "Milton Cambridge", seed=seed)
        path = os.path.join(out, f"{vtype}_{w}_{tod}.json")
        json.dump({"status": "complete", "scenario": s}, open(path, "w"))
        print(path, s["av_readiness"], s["av_score_mean"], len(s["trajectories"]), "points")
