"""Terrain lab: Environment Agency LiDAR (1 m DSM / DTM GeoTIFF tiles, Open Government Licence v3) -> a height grid
in the site frame (metres east / north of the site origin) that the console's line-of-sight model uses, plus a
viewshed per sensor: where a drone at a given height above ground can be seen.

Download tiles yourself from the Defra Data Services Platform (environment.data.gov.uk, "LIDAR Composite Digital
Surface Model (DSM) - 1m" and, optionally, the DTM). Tiles are in British National Grid (EPSG:27700).
Attribution to show: "Contains Environment Agency information (c) Environment Agency copyright and/or database right."
Uses rasterio (BSD-3) and numpy.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import numpy as np

ATTRIBUTION = "Contains Environment Agency information © Environment Agency copyright and/or database right. Open Government Licence v3."
M_PER_DEG_LAT = math.radians(1) * 6371008.8  # same local frame as the console (utils_geo.R) and the phone


def local_to_geo(origin_lat, origin_lon, x, y):
    lat = origin_lat + np.asarray(y) / M_PER_DEG_LAT
    lon = origin_lon + np.asarray(x) / (M_PER_DEG_LAT * math.cos(math.radians(origin_lat)))
    return lat, lon


def _sample(files, lats, lons):
    """Value of the first tile covering each point (nan where none)."""
    import rasterio
    from rasterio.warp import transform
    vals = np.full(lats.shape, np.nan)
    for f in files:
        with rasterio.open(f) as ds:
            xs, ys = transform("EPSG:4326", ds.crs, lons.ravel().tolist(), lats.ravel().tolist())
            xs, ys = np.array(xs), np.array(ys)
            b = ds.bounds
            inside = (xs >= b.left) & (xs < b.right) & (ys > b.bottom) & (ys <= b.top) & np.isnan(vals.ravel())
            if not inside.any():
                continue
            inv = ~ds.transform
            cols, rows = inv * (xs[inside], ys[inside])
            rows = np.clip(np.floor(rows).astype(int), 0, ds.height - 1); cols = np.clip(np.floor(cols).astype(int), 0, ds.width - 1)
            band = ds.read(1, masked=True)
            v = band[np.asarray(rows), np.asarray(cols)]
            v = np.where(np.ma.getmaskarray(v), np.nan, np.ma.getdata(v)).astype(float)
            flat = vals.ravel(); flat[np.where(inside)[0]] = v; vals = flat.reshape(lats.shape)
    return vals


def build_grid(dsm_files, origin_lat, origin_lon, extent_m=500.0, cell_m=2.0, dtm_files=None, site_id=""):
    n = int(2 * extent_m / cell_m) + 1
    g = -extent_m + np.arange(n) * cell_m
    X, Y = np.meshgrid(g, g)
    lat, lon = local_to_geo(origin_lat, origin_lon, X, Y)
    surface = _sample(dsm_files, lat, lon)
    ground = _sample(dtm_files, lat, lon) if dtm_files else None
    cover = float(np.mean(~np.isnan(surface)))
    if cover == 0:
        raise ValueError("No tile covers the site: check the files are DSM tiles around the site (British National Grid).")
    fill = np.nanmedian(surface)
    surface = np.where(np.isnan(surface), fill, surface)
    if ground is not None:
        ground = np.where(np.isnan(ground), np.nanmedian(ground) if not np.all(np.isnan(ground)) else fill, ground)
    return {"site_id": site_id, "origin": {"lat": origin_lat, "lon": origin_lon}, "cell_m": cell_m, "x0": float(g[0]), "y0": float(g[0]),
            "nx": n, "ny": n, "surface": np.round(surface, 2).tolist(), "ground": None if ground is None else np.round(ground, 2).tolist(),
            "coverage": round(cover, 3), "attribution": ATTRIBUTION, "dsm_files": [Path(f).name for f in dsm_files],
            "dtm_files": [Path(f).name for f in (dtm_files or [])]}


def _interp(grid, arr, x, y):
    c = grid["cell_m"]
    fx = (np.asarray(x) - grid["x0"]) / c
    fy = (np.asarray(y) - grid["y0"]) / c
    i = np.clip(np.floor(fx).astype(int), 0, grid["nx"] - 2); j = np.clip(np.floor(fy).astype(int), 0, grid["ny"] - 2)
    ax = np.clip(fx - i, 0, 1); ay = np.clip(fy - j, 0, 1)
    return (arr[j, i] * (1 - ax) * (1 - ay) + arr[j, i + 1] * ax * (1 - ay) + arr[j + 1, i] * (1 - ax) * ay + arr[j + 1, i + 1] * ax * ay)


def ground_height(grid, x, y):
    S = np.asarray(grid["surface"])
    G = np.asarray(grid["ground"]) if grid.get("ground") is not None else None
    return _interp(grid, G if G is not None else S, x, y)


def visible(grid, sx, sy, s_height_m, tx, ty, t_alt_m, step_m=2.0, clearance_m=0.5):
    """True when the straight line from the sensor (ground + mast) to the target (ground + height) clears the surface."""
    S = np.asarray(grid["surface"])
    z0 = float(ground_height(grid, sx, sy)) + s_height_m
    z1 = float(ground_height(grid, tx, ty)) + t_alt_m
    d = math.hypot(tx - sx, ty - sy)
    n = max(2, int(d / step_m))
    t = np.linspace(0, 1, n)[1:-1]
    if len(t) == 0:
        return True
    xs, ys = sx + (tx - sx) * t, sy + (ty - sy) * t
    surf = _interp(grid, S, xs, ys)
    line = z0 + (z1 - z0) * t
    # Ignore the first 3 m around the sensor (its own mast / tripod sits in the DSM).
    near = np.hypot(xs - sx, ys - sy) < 3
    return bool(np.all((surf <= line + clearance_m) | near))


def viewshed(grid, sensor, alt_m=30.0, cell_m=10.0, extent_m=None):
    """Visibility grid (1 visible, 0 blocked, nan outside range / view) for one sensor."""
    ext = extent_m or (grid["nx"] - 1) * grid["cell_m"] / 2
    g = np.arange(-ext, ext + 1e-9, cell_m)
    vis = np.full((len(g), len(g)), np.nan)
    sx, sy = float(sensor["x"]), float(sensor["y"])
    rng_m = float(sensor.get("range_m", 300)); fov = float(sensor.get("fov_deg", 360)); hd = float(sensor.get("heading_deg", 0))
    for j, y in enumerate(g):
        for i, x in enumerate(g):
            dx, dy = x - sx, y - sy
            r = math.hypot(dx, dy)
            if r > rng_m or r < 1:
                continue
            if fov < 359 and abs((math.degrees(math.atan2(dx, dy)) - hd + 180) % 360 - 180) > fov / 2:
                continue
            vis[j, i] = 1.0 if visible(grid, sx, sy, float(sensor.get("height_m", 6)), x, y, alt_m) else 0.0
    return {"x0": float(g[0]), "y0": float(g[0]), "cell_m": cell_m, "n": len(g), "visible": vis.tolist()}


def viewsheds(grid, sensors, alt_m=30.0, cell_m=10.0):
    out = {}
    for s in sensors:
        v = viewshed(grid, s, alt_m, cell_m)
        a = np.asarray(v["visible"], dtype=float)
        inr = ~np.isnan(a)
        v["blocked_share"] = round(float(1 - np.nanmean(a)) if inr.any() else 0.0, 3)
        out[s["id"]] = v
    return out


def make_test_tile(path, origin_lat, origin_lon, size_m=600, base=10.0, blocks=((60, 0, 30, 30, 15.0),)):
    """A synthetic DSM tile in British National Grid around the origin (for tests and demos): flat ground at
    `base` m with rectangular blocks (x, y, width, depth, height) in the site frame."""
    import rasterio
    from rasterio.transform import from_origin
    from rasterio.warp import transform
    (ex,), (ny,) = transform("EPSG:4326", "EPSG:27700", [origin_lon], [origin_lat])
    n = int(size_m)
    left, top = ex - size_m / 2, ny + size_m / 2
    data = np.full((n, n), base, dtype=np.float32)
    for (bx, by, w, d, h) in blocks:
        c0 = int((bx - w / 2) + size_m / 2); c1 = int((bx + w / 2) + size_m / 2)
        r0 = int(size_m / 2 - (by + d / 2)); r1 = int(size_m / 2 - (by - d / 2))
        data[max(0, r0):r1, max(0, c0):c1] = base + h
    with rasterio.open(path, "w", driver="GTiff", height=n, width=n, count=1, dtype="float32", crs="EPSG:27700",
                       transform=from_origin(left, top, 1.0, 1.0), nodata=-9999) as ds:
        ds.write(data, 1)
    return str(path)
