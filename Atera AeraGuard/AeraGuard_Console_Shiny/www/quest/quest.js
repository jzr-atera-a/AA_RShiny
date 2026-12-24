// AeraGuard Console: Meta Quest 3 viewer (www/quest/quest.js)
// Data: scene.json (prison + maps as layers), live.json (tracks, alerts, test drone), panels.json (dashboards).
// Site frame: x metres east, y metres north, alt metres up. Three.js: X = east, Y = up, Z = south (so -Z is north).
// Everything is placed from the XR session's local-floor origin; nothing follows the head (see utils_quest.R).
import * as THREE from 'three';
import { OrbitControls } from './vendor/OrbitControls.js';

// ---------------------------------------------------------------------------------------------- data sources
const qs = new URLSearchParams(location.search);
const PREVIEW = qs.get('preview') === '1';
let TOKEN = '';
try {
  const h = new URLSearchParams(location.hash.replace(/^#/, ''));
  TOKEN = h.get('k') || sessionStorage.getItem('ag_quest_k') || '';
  if (h.get('k')) { sessionStorage.setItem('ag_quest_k', TOKEN); history.replaceState(null, '', location.pathname + location.search); }
} catch (e) { /* storage blocked: keep the token in memory only */ }
const SRC = PREVIEW
  ? { scene: qs.get('scene'), live: qs.get('live'), panels: qs.get('panels') }
  : { scene: '/api/scene', live: '/api/live', panels: '/api/panels' };

async function getJSON(url) {
  const r = await fetch(url, { headers: TOKEN ? { 'X-Quest-Token': TOKEN } : {}, cache: 'no-store' });
  if (r.status === 401) throw new Error('Token missing or wrong: open the full address the console shows (it ends in #k=...)');
  if (!r.ok) throw new Error(url.split('?')[0] + ': HTTP ' + r.status);
  return r.json();
}

// ---------------------------------------------------------------------------------------------- renderer
const canvas = document.getElementById('c');
const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true });
renderer.setPixelRatio(Math.min(2, window.devicePixelRatio || 1));
renderer.setSize(window.innerWidth, window.innerHeight);
renderer.xr.enabled = true;
renderer.xr.setReferenceSpaceType('local-floor');
const scene = new THREE.Scene();
const BG = new THREE.Color(0x0B1A24);
scene.background = BG;
const camera = new THREE.PerspectiveCamera(60, window.innerWidth / window.innerHeight, 0.01, 60);
camera.position.set(0, 2.05, 1.75);   // desktop / preview: back far enough to see the table, the dashboards and the menu
scene.add(new THREE.HemisphereLight(0xffffff, 0x445566, 2.2));
const sun = new THREE.DirectionalLight(0xffffff, 1.6); sun.position.set(1, 3, 1); scene.add(sun);

const TABLE_Y = 0.85, TABLE_Z = -0.95;
const controls = new OrbitControls(camera, canvas);
controls.target.set(0, 1.2, -0.9);
controls.enableDamping = true; controls.maxDistance = 6; controls.minDistance = 0.3;
controls.update();

// room: a floor grid shown in VR and on the desktop, hidden in AR (the real room shows through)
const room = new THREE.Group(); scene.add(room);
const grid = new THREE.GridHelper(8, 32, 0x2E4A5C, 0x1B3140); room.add(grid);

// the table: a fixed place in the room; 'world' holds the site in metres, scaled onto it
const table = new THREE.Group(); table.position.set(0, TABLE_Y, TABLE_Z); scene.add(table);
const top = new THREE.Mesh(new THREE.CylinderGeometry(0.6, 0.6, 0.03, 64), new THREE.MeshStandardMaterial({ color: 0x14232E, roughness: 0.9 }));
top.position.y = -0.016; table.add(top);
const world = new THREE.Group(); table.add(world);

const S = { scene: null, live: null, panels: null, layers: new Set(), panelSel: [], exag: 2, tableM: 1.1, replay: false,
            replaySpeed: 4, replayT: 0, focus: null, liveAt: 0, err: '', mode: 'desktop', counts: {} };
window.__ag = S;  // read by the console's browser test

function loadPrefs() { try { return JSON.parse(localStorage.getItem('ag_quest_prefs') || 'null'); } catch (e) { return null; } }
function savePrefs() { try { localStorage.setItem('ag_quest_prefs', JSON.stringify({ layers: [...S.layers], panels: S.panelSel, exag: S.exag, v: S.scene && S.scene.version })); } catch (e) { /* ignore */ } }

// ---------------------------------------------------------------------------------------------- helpers
const COL = { brand: '#0E8C7A', ok: '#1E9E62', warn: '#D68910', error: '#C0392B', idle: '#5B6B7A', text: '#E8EEF2', sub: '#9FB3C2',
              wall: 0x8796A5, wing: 0xA9746E, yard: 0xE9D8A6, ground: 0x2A4436, cam: 0x2E86C1, aco: 0x8E44AD, zone: 0xB0457B,
              plan: 0x3498DB, flown: 0xE67E22, drone: 0xF39C12, track_drone: 0xE74C3C, track_other: 0x2ECC71, fence: 0x1ABC9C, nofly: 0xC0392B };
let C = { x: 0, y: 0 }, R = 200;
function v3(x, y, alt) { return new THREE.Vector3(x - C.x, alt || 0, -(y - C.y)); }
function group(id) { const g = new THREE.Group(); g.name = id; g.userData.layer = id; world.add(g); return g; }
function lineMat(color, opts = {}) { return new THREE.LineBasicMaterial(Object.assign({ color, transparent: true, opacity: 0.95 }, opts)); }
function polyLine(pts, mat, closed) {
  const g = new THREE.BufferGeometry().setFromPoints(pts);
  return closed ? new THREE.LineLoop(g, mat) : new THREE.Line(g, mat);
}
function shapeOf(pts) {
  const s = new THREE.Shape();
  pts.forEach((p, i) => { const x = p[0] - C.x, y = p[1] - C.y; i ? s.lineTo(x, y) : s.moveTo(x, y); });
  return s;
}
function extrude(pts, h, mat, base = 0) {
  const g = new THREE.ExtrudeGeometry(shapeOf(pts), { depth: h, bevelEnabled: false });
  g.rotateX(-Math.PI / 2);           // shape (x, north) extruded up: (x, y, z) -> (x, z, -y)
  const m = new THREE.Mesh(g, mat); m.position.y = base; return m;
}
function flat(pts, mat, y = 0.2) {
  const g = new THREE.ShapeGeometry(shapeOf(pts)); g.rotateX(-Math.PI / 2);
  const m = new THREE.Mesh(g, mat); m.position.y = y; return m;
}
function textSprite(text, opts = {}) {
  const fs = opts.size || 40, pad = 12;
  const c = document.createElement('canvas'), x = c.getContext('2d');
  x.font = `600 ${fs}px system-ui, sans-serif`;
  const w = Math.ceil(x.measureText(text).width) + pad * 2; c.width = w; c.height = fs + pad * 2;
  x.font = `600 ${fs}px system-ui, sans-serif`;
  x.fillStyle = opts.bg || 'rgba(8,20,28,0.72)'; roundRect(x, 0, 0, c.width, c.height, 10); x.fill();
  x.fillStyle = opts.color || '#fff'; x.textBaseline = 'middle'; x.fillText(text, pad, c.height / 2 + 1);
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace;
  const sp = new THREE.Sprite(new THREE.SpriteMaterial({ map: t, depthTest: false, transparent: true }));
  const hM = opts.h || 9;            // height in site metres (the table scale shrinks it)
  sp.scale.set(hM * c.width / c.height, hM, 1); sp.renderOrder = 10;
  sp.userData.baseH = hM;
  return sp;
}
function roundRect(x, a, b, w, h, r) { x.beginPath(); x.moveTo(a + r, b); x.arcTo(a + w, b, a + w, b + h, r); x.arcTo(a + w, b + h, a, b + h, r); x.arcTo(a, b + h, a, b, r); x.arcTo(a, b, a + w, b, r); x.closePath(); }
function heatColor(v, kind) {
  if (kind === 'coverage') { const c = new THREE.Color(); c.setHSL(0.33 * Math.max(0, Math.min(1, v)), 0.75, 0.45); return c; }
  const c = new THREE.Color(); c.setHSL(kind === 'missed' ? 0.0 : kind === 'false' ? 0.08 : 0.55, 0.85, 0.65 - 0.35 * Math.max(0, Math.min(1, v))); return c;
}
function disposeGroup(g) {
  g.traverse(o => { if (o.geometry) o.geometry.dispose(); if (o.material) { (Array.isArray(o.material) ? o.material : [o.material]).forEach(m => { if (m.map) m.map.dispose(); m.dispose(); }); } });
  while (g.children.length) g.remove(g.children[0]);
}

// ---------------------------------------------------------------------------------------------- static scene (maps)
const L = {};  // layer id -> group
function buildScene(sc) {
  disposeGroup(world); for (const k in L) delete L[k];
  C = { x: sc.site.centre[0], y: sc.site.centre[1] }; R = sc.site.radius_m;
  S.tableM = sc.options.table_m || 1.1;
  const sMeters = S.tableM / (2 * R);
  top.scale.set(S.tableM / 1.2 + 0.03, 1, S.tableM / 1.2 + 0.03);
  for (const l of sc.layers) L[l.id] = group(l.id);
  // ground disc and compass
  const gnd = new THREE.Mesh(new THREE.CircleGeometry(R, 72), new THREE.MeshStandardMaterial({ color: COL.ground, roughness: 1 }));
  gnd.rotation.x = -Math.PI / 2; gnd.position.y = 0.05; world.add(gnd);
  const n = textSprite('N', { h: 14, bg: 'rgba(14,140,122,0.85)' }); n.position.copy(v3(C.x, C.y + R - 14, 4)); world.add(n);
  // prison
  const wallMat = new THREE.MeshStandardMaterial({ color: COL.wall, roughness: 0.8, side: THREE.DoubleSide });
  for (const w of sc.walls) {
    const p = w.pts;
    for (let i = 0; i < p.length - 1; i++) {
      const a = p[i], b = p[i + 1], len = Math.hypot(b[0] - a[0], b[1] - a[1]);
      if (len < 0.1) continue;
      const m = new THREE.Mesh(new THREE.BoxGeometry(len, w.h, 0.8), wallMat);
      m.position.copy(v3((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, w.h / 2));
      m.rotation.y = Math.atan2(b[1] - a[1], b[0] - a[0]);
      L.site.add(m);
    }
  }
  const wingMat = new THREE.MeshStandardMaterial({ color: COL.wing, roughness: 0.85 });
  const yardMat = new THREE.MeshStandardMaterial({ color: COL.yard, roughness: 1, side: THREE.DoubleSide });
  for (const a of sc.wings) L.site.add(extrude(a.pts, a.h, wingMat));
  for (const a of sc.yards) L.site.add(flat(a.pts, yardMat, 0.15));
  for (const a of sc.wings.concat(sc.yards)) {
    const t = textSprite(a.name, { h: 9 }); t.position.copy(v3(a.centre[0], a.centre[1], (a.h || 0) + 9)); L.labels.add(t);
  }
  // restricted zone
  const zr = sc.site.zone_m, zp = [];
  for (let i = 0; i <= 96; i++) { const t = i / 96 * Math.PI * 2; zp.push(v3(C.x + Math.sin(t) * Math.min(zr, R), C.y + Math.cos(t) * Math.min(zr, R), 0.6)); }
  L.zone.add(polyLine(zp, lineMat(COL.zone)));
  // sensors and fields of view
  for (const s of sc.sensors) {
    const cam = s.type === 'camera', col = cam ? COL.cam : s.type === 'acoustic' ? COL.aco : 0x95A5A6;
    const mast = new THREE.Mesh(new THREE.CylinderGeometry(1.2, 1.2, s.h, 8), new THREE.MeshStandardMaterial({ color: col }));
    mast.position.copy(v3(s.x, s.y, s.h / 2)); L.sensors.add(mast);
    const head = new THREE.Mesh(new THREE.SphereGeometry(3, 12, 8), new THREE.MeshStandardMaterial({ color: col, emissive: col, emissiveIntensity: 0.4 }));
    head.position.copy(v3(s.x, s.y, s.h)); head.userData.unstretch = true; L.sensors.add(head);
    const lab = textSprite(s.name || s.id, { h: 7.5, color: '#D6EAF8' }); lab.position.copy(v3(s.x, s.y, s.h + 10)); L.labels.add(lab);
    const rng = Math.max(10, Math.min(s.range || 100, R - Math.hypot(s.x - C.x, s.y - C.y)));   // kept on the table
    if (cam) {
      const fov = (s.fov || 60) * Math.PI / 180, hd = (s.heading || 0) * Math.PI / 180;
      const g = new THREE.CircleGeometry(rng, 28, Math.PI / 2 - hd - fov / 2, fov); g.rotateX(-Math.PI / 2);
      const m = new THREE.Mesh(g, new THREE.MeshBasicMaterial({ color: col, transparent: true, opacity: 0.14, side: THREE.DoubleSide, depthWrite: false }));
      m.position.copy(v3(s.x, s.y, s.h)); L.fov.add(m);
      const e = [v3(s.x, s.y, s.h)];
      for (let i = 0; i <= 12; i++) { const a = hd - fov / 2 + fov * i / 12; e.push(v3(s.x + Math.sin(a) * rng, s.y + Math.cos(a) * rng, s.h)); }
      e.push(v3(s.x, s.y, s.h)); L.fov.add(polyLine(e, lineMat(col, { opacity: 0.6 })));
    } else {
      const ring = []; for (let i = 0; i <= 64; i++) { const t = i / 64 * Math.PI * 2; ring.push(v3(s.x + Math.sin(t) * rng, s.y + Math.cos(t) * rng, 1)); }
      L.fov.add(polyLine(ring, lineMat(col, { opacity: 0.55 })));
    }
  }
  // LiDAR terrain
  if (sc.terrain && sc.terrain.nx > 1) {
    const t = sc.terrain, g = new THREE.BufferGeometry(), pos = [], colr = [], idx = [];
    const zmax = Math.max(1, ...t.z);
    for (let j = 0; j < t.ny; j++) for (let i = 0; i < t.nx; i++) {
      const z = t.z[j * t.nx + i], p = v3(t.x0 + i * t.cell, t.y0 + j * t.cell, z + 0.1);
      pos.push(p.x, p.y, p.z); const c = new THREE.Color(); c.setHSL(0.3 - 0.25 * z / zmax, 0.5, 0.35 + 0.3 * z / zmax); colr.push(c.r, c.g, c.b);
    }
    for (let j = 0; j < t.ny - 1; j++) for (let i = 0; i < t.nx - 1; i++) { const a = j * t.nx + i; idx.push(a, a + 1, a + t.nx, a + 1, a + t.nx + 1, a + t.nx); }
    g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(colr, 3)); g.setIndex(idx); g.computeVertexNormals();
    L.terrain.add(new THREE.Mesh(g, new THREE.MeshStandardMaterial({ vertexColors: true, transparent: true, opacity: 0.75, side: THREE.DoubleSide })));
    const at = textSprite('Terrain: ' + (t.attribution || 'LiDAR'), { h: 6 }); at.position.copy(v3(C.x - R * 0.6, C.y - R * 0.85, 4)); L.terrain.add(at);
  }
  // heatmaps as tiles on the ground
  const heatLayer = { coverage: 'coverage', detected: 'heat_detected', missed: 'heat_missed', false: 'heat_false' };
  for (const k in heatLayer) {
    const h = sc.heat && sc.heat[k]; if (!h || !h.cells.length) continue;
    const g = new THREE.PlaneGeometry(h.cell * 0.96, h.cell * 0.96); g.rotateX(-Math.PI / 2);
    const mesh = new THREE.InstancedMesh(g, new THREE.MeshBasicMaterial({ transparent: true, opacity: k === 'coverage' ? 0.5 : 0.7, depthWrite: false }), h.cells.length);
    const m4 = new THREE.Matrix4();
    h.cells.forEach((c, i) => { const p = v3(c[0], c[1], 0.9 + (k === 'coverage' ? 0 : 0.3)); m4.makeTranslation(p.x, p.y, p.z); mesh.setMatrixAt(i, m4); mesh.setColorAt(i, heatColor(c[2], k)); });
    L[heatLayer[k]].add(mesh);
  }
  // test drone: geofence, ceiling, no-fly volumes, plan, flown path, detection check
  const d = sc.drone;
  if (d) {
    const lp = d.launch, gr = d.geofence_m, ce = d.ceiling_m;
    const fenceMat = lineMat(COL.fence, { opacity: 0.4 });
    for (const z of [0.8, ce]) { const c = []; for (let i = 0; i <= 72; i++) { const t = i / 72 * Math.PI * 2; c.push(v3(lp[0] + Math.sin(t) * gr, lp[1] + Math.cos(t) * gr, z)); } L.geofence.add(polyLine(c, fenceMat)); }
    for (let i = 0; i < 8; i++) { const t = i / 8 * Math.PI * 2; L.geofence.add(polyLine([v3(lp[0] + Math.sin(t) * gr, lp[1] + Math.cos(t) * gr, 0.8), v3(lp[0] + Math.sin(t) * gr, lp[1] + Math.cos(t) * gr, ce)], fenceMat)); }
    const pad = new THREE.Mesh(new THREE.CylinderGeometry(5, 5, 0.6, 24), new THREE.MeshStandardMaterial({ color: 0xF1C40F })); pad.position.copy(v3(lp[0], lp[1], 0.4)); L.geofence.add(pad);
    const lt = textSprite('Launch', { h: 6, bg: 'rgba(241,196,15,0.85)', color: '#111' }); lt.position.copy(v3(lp[0], lp[1], 10)); L.geofence.add(lt);
    const nfMat = new THREE.MeshStandardMaterial({ color: COL.nofly, transparent: true, opacity: 0.18, depthWrite: false, side: THREE.DoubleSide });
    for (const z of d.no_fly || []) if (z.pts.length > 2) L.nofly.add(extrude(z.pts, Math.max(1, z.top), nfMat));
  }
  if (sc.plan && sc.plan.samples.length > 1) {
    const pts = [];
    for (const p of sc.plan.samples) { const q = v3(p[1], p[2], p[3]); if (!pts.length || q.distanceTo(pts[pts.length - 1]) > 0.3) pts.push(q); }
    const tube = new THREE.Mesh(new THREE.TubeGeometry(new THREE.CatmullRomCurve3(pts, false, 'catmullrom', 0.1), Math.min(800, pts.length * 3), 0.9, 6, false),
      new THREE.MeshStandardMaterial({ color: sc.plan.ok ? COL.plan : COL.error, emissive: COL.plan, emissiveIntensity: 0.25, transparent: true, opacity: 0.75 }));
    L.plan.add(tube);
    const drop = []; for (let i = 0; i < pts.length; i += Math.max(1, Math.floor(pts.length / 40))) drop.push(pts[i].clone(), new THREE.Vector3(pts[i].x, 0.5, pts[i].z));
    L.plan.add(new THREE.LineSegments(new THREE.BufferGeometry().setFromPoints(drop), lineMat(COL.plan, { opacity: 0.25 })));
    ghost = droneModel(0x5DADE2, 0.55); L.plan.add(ghost);
    const pl = textSprite('Planned: ' + (sc.plan.pattern || 'path') + (sc.plan.summary && sc.plan.summary.length_m ? ` ${Math.round(sc.plan.summary.length_m)} m` : ''), { h: 6, color: '#AED6F1' });
    pl.position.copy(pts[Math.floor(pts.length / 2)]).add(new THREE.Vector3(0, 12, 0)); L.plan.add(pl);
  } else ghost = null;
  if (ghost) ghost.visible = false;
  if (sc.flight && sc.flight.pts.length > 1) L.flown.add(polyLine(sc.flight.pts.map(p => v3(p[0], p[1], p[2])), lineMat(COL.flown, { opacity: 0.85 })));
  if (sc.detection && sc.detection.pts.length) {
    const g = new THREE.BufferGeometry(), pos = [], colr = [];
    for (const p of sc.detection.pts) { const q = v3(p[0], p[1], p[2]); pos.push(q.x, q.y, q.z); const c = new THREE.Color(p[3] ? 0x2ECC71 : 0xE74C3C); colr.push(c.r, c.g, c.b); }
    g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(colr, 3));
    L.detection.add(new THREE.Points(g, new THREE.PointsMaterial({ size: 4, vertexColors: true, sizeAttenuation: true })));
  }
  // dynamic groups (rebuilt from live.json)
  for (const id of ['tracks', 'trails', 'bearings', 'alerts', 'drone']) { if (!L[id]) L[id] = group(id); }
  world.scale.set(sMeters, sMeters, sMeters);
  applyExag(); applyLayers();
  S.counts.scene = world.children.reduce((n, g) => n + g.children.length, 0);
}

let ghost = null;
function droneModel(color, opacity = 1) {
  const g = new THREE.Group(); g.userData.unstretch = true;
  const mat = new THREE.MeshStandardMaterial({ color, emissive: color, emissiveIntensity: 0.35, transparent: opacity < 1, opacity });
  g.add(new THREE.Mesh(new THREE.BoxGeometry(5, 1.6, 5), mat));
  for (const [x, z] of [[4, 4], [-4, 4], [4, -4], [-4, -4]]) { const r = new THREE.Mesh(new THREE.CylinderGeometry(2.6, 2.6, 0.4, 14), mat); r.position.set(x, 1, z); g.add(r); }
  const nose = new THREE.Mesh(new THREE.ConeGeometry(1.2, 3, 8), new THREE.MeshStandardMaterial({ color: 0xffffff })); nose.rotation.x = -Math.PI / 2; nose.position.set(0, 0, -4.5); g.add(nose);
  return g;
}

// heights are exaggerated on the table (walls are only ~5 m on a ~400 m site); markers keep their shape
function applyExag() {
  world.scale.y = world.scale.x * S.exag;
  world.traverse(o => {
    if (o.isSprite && o.userData.baseH) o.scale.y = o.userData.baseH / S.exag;
    else if (o.userData && o.userData.unstretch) o.scale.y = 1 / S.exag;
  });
}
function applyLayers() { for (const id in L) L[id].visible = S.layers.has(id); }

// ---------------------------------------------------------------------------------------------- live layer
const tmpV = new THREE.Vector3();
function buildLive(lv) {
  for (const id of ['tracks', 'trails', 'bearings', 'alerts', 'drone']) disposeGroup(L[id]);
  for (const t of lv.tracks) {
    const col = t.drone ? COL.track_drone : COL.track_other;
    const m = new THREE.Mesh(new THREE.SphereGeometry(t.drone ? 4.5 : 3, 14, 10), new THREE.MeshStandardMaterial({ color: col, emissive: col, emissiveIntensity: 0.5 }));
    m.position.copy(v3(t.x, t.y, t.alt)); m.userData.unstretch = true; L.tracks.add(m);
    L.tracks.add(polyLine([v3(t.x, t.y, t.alt), v3(t.x, t.y, 0.5)], lineMat(col, { opacity: 0.45 })));
    const lab = textSprite(`${t.id} ${t.cls} ${Math.round(100 * t.conf)}%`, { h: 7.5, color: t.drone ? '#F5B7B1' : '#ABEBC6' });
    lab.position.copy(v3(t.x, t.y, t.alt + 9)); L.tracks.add(lab);
  }
  for (const tr of lv.trails) L.trails.add(polyLine(tr.pts.map(p => v3(p[0], p[1], p[2])), lineMat(tr.drone ? COL.track_drone : COL.track_other, { opacity: 0.55 })));
  for (const b of lv.bearings) {
    const az = b.bearing * Math.PI / 180, el = (b.elev || 0) * Math.PI / 180, r = Math.min(b.range || 150, R);
    L.bearings.add(polyLine([v3(b.x, b.y, b.h), v3(b.x + Math.sin(az) * Math.cos(el) * r, b.y + Math.cos(az) * Math.cos(el) * r, b.h + Math.sin(el) * r)], lineMat(0xF4D03F, { opacity: 0.6 })));
  }
  for (const a of lv.alerts) {
    if (a.ack || a.x == null || a.age_s > 120) continue;
    const ring = new THREE.Mesh(new THREE.TorusGeometry(10, 1.2, 8, 32), new THREE.MeshBasicMaterial({ color: 0xFF3B30, transparent: true, opacity: 0.9 }));
    ring.rotation.x = Math.PI / 2; ring.position.copy(v3(a.x, a.y, 1.5)); ring.userData.pulse = true; L.alerts.add(ring);
  }
  const d = lv.drone;
  if (d) {
    const m = droneModel(COL.drone); m.position.copy(v3(d.x, d.y, d.alt)); m.rotation.y = -(d.heading || 0) * Math.PI / 180; L.drone.add(m);
    if (d.sigma > 0.5) { const ring = new THREE.Mesh(new THREE.RingGeometry(Math.max(1, d.sigma) - 0.6, Math.max(1, d.sigma), 32), new THREE.MeshBasicMaterial({ color: COL.drone, transparent: true, opacity: 0.6, side: THREE.DoubleSide }));
      ring.rotation.x = -Math.PI / 2; ring.position.copy(v3(d.x, d.y, 0.8)); L.drone.add(ring); }
    L.drone.add(polyLine([v3(d.x, d.y, d.alt), v3(d.x, d.y, 0.5)], lineMat(COL.drone, { opacity: 0.6 })));
    if (d.trail && d.trail.length > 1) L.drone.add(polyLine(d.trail.map(p => v3(p[0], p[1], p[2])), lineMat(0xF5B041)));
    const lab = textSprite(`Test drone ${d.sim ? '(SIM) ' : ''}${d.mode} ${d.alt.toFixed(0)} m${d.battery != null ? ' ' + d.battery + '%' : ''}`, { h: 8, bg: 'rgba(243,156,18,0.9)', color: '#111' });
    lab.position.copy(v3(d.x, d.y, d.alt + 11)); L.drone.add(lab);
  }
  applyExag(); applyLayers();
  S.counts.tracks = lv.tracks.length; S.counts.drone = d ? 1 : 0;
}

// ---------------------------------------------------------------------------------------------- dashboards
const PW = 1024, PH = 640;
const panelRoot = new THREE.Group(); scene.add(panelRoot);
const panelMeshes = new Map();   // id -> {mesh, canvas, ctx, tex, home}
// fixed places round the user (world origin), never from the head: two rows, the middle low spot left free
// the low left place is the menu's, so dashboards go top row first, then right, then the far sides
const SLOTS = [[-24, 1.8], [24, 1.8], [-64, 1.8], [64, 1.8], [64, 1.18], [-102, 1.55], [102, 1.55], [104, 0.98]];
const PANEL_R = 1.75, PANEL_W = 0.78, PANEL_H = PANEL_W * PH / PW;
function slotPose(i) {
  const [deg, y] = SLOTS[i % SLOTS.length], a = deg * Math.PI / 180;
  const cz = TABLE_Z * 0.35;
  const p = new THREE.Vector3(Math.sin(a) * PANEL_R, y, cz - Math.cos(a) * PANEL_R);
  const o = new THREE.Object3D(); o.position.copy(p); o.lookAt(0, 1.55, 0.3);   // the plane's front (+Z) turns to the user's eyes
  return { pos: p, quat: o.quaternion.clone() };
}
function ensurePanel(id) {
  if (panelMeshes.has(id)) return panelMeshes.get(id);
  const canvas = document.createElement('canvas'); canvas.width = PW; canvas.height = PH;
  const tex = new THREE.CanvasTexture(canvas); tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = 4;
  const mesh = new THREE.Mesh(new THREE.PlaneGeometry(PANEL_W, PANEL_H), new THREE.MeshBasicMaterial({ map: tex, transparent: true, side: THREE.DoubleSide }));
  mesh.userData = { kind: 'panel', id };
  panelRoot.add(mesh);
  const rec = { mesh, canvas, ctx: canvas.getContext('2d'), tex, home: null };
  panelMeshes.set(id, rec); return rec;
}
function layoutPanels() {
  const sel = S.panelSel.slice(0, 8);
  for (const [id, rec] of panelMeshes) rec.mesh.visible = sel.includes(id);
  sel.forEach((id, i) => {
    const rec = ensurePanel(id); rec.home = slotPose(i); rec.mesh.visible = true;
    if (S.focus !== id) { rec.mesh.position.copy(rec.home.pos); rec.mesh.quaternion.copy(rec.home.quat); rec.mesh.scale.setScalar(1); }
  });
  if (S.focus) {
    const rec = panelMeshes.get(S.focus);
    if (rec && rec.mesh.visible) { rec.mesh.position.set(0, 1.66, -0.7); rec.mesh.lookAt(0, 1.6, 0.3); rec.mesh.scale.setScalar(1.25); }   // above the table, which stays in view
  }
}
function drawPanel(rec, p) {
  const x = rec.ctx; const tone = COL[p.tone] || COL.brand;
  x.clearRect(0, 0, PW, PH);
  x.fillStyle = 'rgba(9,22,31,0.92)'; roundRect(x, 0, 0, PW, PH, 26); x.fill();
  x.strokeStyle = tone; x.lineWidth = 6; roundRect(x, 3, 3, PW - 6, PH - 6, 24); x.stroke();
  x.fillStyle = tone; roundRect(x, 0, 0, PW, 92, 26); x.fill(); x.fillRect(0, 60, PW, 32);
  x.fillStyle = '#fff'; x.font = '700 44px system-ui'; x.textBaseline = 'middle'; x.fillText(p.title, 30, 47);
  x.font = '400 24px system-ui'; x.textAlign = 'right'; x.fillStyle = 'rgba(255,255,255,0.85)'; x.fillText(p.from || '', PW - 30, 49); x.textAlign = 'left';
  let y = 116;
  if (p.kpis && p.kpis.length) {
    const n = Math.min(4, p.kpis.length), w = (PW - 60 - (n - 1) * 16) / n;
    p.kpis.slice(0, 4).forEach((k, i) => {
      const x0 = 30 + i * (w + 16);
      x.fillStyle = 'rgba(255,255,255,0.06)'; roundRect(x, x0, y, w, 128, 14); x.fill();
      x.fillStyle = COL[k.tone] || COL.brand; x.fillRect(x0, y + 10, 6, 108);
      x.fillStyle = COL.sub; x.font = '600 22px system-ui'; x.fillText(fit(x, k.label.toUpperCase(), w - 30), x0 + 20, y + 28);
      x.fillStyle = COL.text; x.font = '700 44px system-ui'; x.fillText(fit(x, k.value, w - 30), x0 + 20, y + 72);
      x.fillStyle = COL.sub; x.font = '400 21px system-ui'; x.fillText(fit(x, k.sub || '', w - 30), x0 + 20, y + 108);
    });
    y += 150;
  }
  const bottom = PH - 26;
  if (p.bars && p.bars.values.length) {
    const n = p.bars.values.length, h = bottom - y - 50, bw = (PW - 80) / n;
    x.fillStyle = COL.sub; x.font = '400 22px system-ui'; x.fillText(p.bars.unit || '', 30, y + 14);
    p.bars.values.forEach((v, i) => {
      const bh = Math.max(2, h * (v == null ? 0 : v) / (p.bars.max || 100)), x0 = 40 + i * bw + bw * 0.15;
      x.fillStyle = v >= 90 ? COL.ok : v >= 60 ? COL.warn : COL.error; x.fillRect(x0, y + 30 + h - bh, bw * 0.7, bh);
      x.fillStyle = COL.text; x.font = '600 22px system-ui'; x.textAlign = 'center';
      x.fillText(v == null ? '-' : v + '%', x0 + bw * 0.35, y + 20 + h - bh);
      x.fillStyle = COL.sub; x.font = '400 19px system-ui'; x.fillText(fit(x, String(p.bars.labels[i]), bw - 6), x0 + bw * 0.35, bottom - 8); x.textAlign = 'left';
    });
  } else if (p.series && p.series.values && p.series.values.length > 1) {
    const v = p.series.values, lo = Math.min(...v), hi = Math.max(...v), h = bottom - y - 50;
    x.fillStyle = COL.sub; x.font = '400 22px system-ui'; x.fillText(`${p.series.label}   min ${lo}  max ${hi}`, 30, y + 14);
    x.strokeStyle = tone; x.lineWidth = 5; x.beginPath();
    v.forEach((q, i) => { const px = 30 + (PW - 60) * i / (v.length - 1), py = y + 34 + h - h * (q - lo) / Math.max(1e-6, hi - lo); i ? x.lineTo(px, py) : x.moveTo(px, py); });
    x.stroke();
  } else if (p.rows && p.rows.length) {
    const cols = (p.header || p.rows[0]).length, rh = Math.min(52, (bottom - y - 40) / Math.min(p.rows.length, 8));
    const cw = cols === 3 ? [0.52, 0.16, 0.32] : cols === 4 ? [0.12, 0.5, 0.2, 0.18] : Array(cols).fill(1 / cols);
    const xs = []; let acc = 30; cw.forEach(c => { xs.push(acc); acc += c * (PW - 60); });
    if (p.header) { x.fillStyle = COL.sub; x.font = '600 21px system-ui'; p.header.forEach((h, i) => x.fillText(String(h).toUpperCase(), xs[i], y + 10)); y += 34; }
    p.rows.slice(0, 8).forEach((r, j) => {
      if (j % 2 === 0) { x.fillStyle = 'rgba(255,255,255,0.04)'; x.fillRect(20, y - rh / 2 + 4, PW - 40, rh); }
      r.forEach((c, i) => {
        const s = String(c); const st = { pass: COL.ok, watch: COL.warn, fail: COL.error, 'not yet': COL.idle }[s];
        x.fillStyle = st || COL.text; x.font = (st ? '700 ' : '400 ') + '23px system-ui';
        x.fillText(fit(x, s, cw[i] * (PW - 60) - 14), xs[i], y + 6);
      });
      y += rh;
    });
  } else if (p.items && p.items.length) {
    p.items.slice(0, 6).forEach(it => {
      x.fillStyle = COL[it.tone] || COL.idle; x.beginPath(); x.arc(44, y + 16, 9, 0, Math.PI * 2); x.fill();
      x.fillStyle = COL.text; x.font = '600 27px system-ui'; x.fillText(fit(x, it.text, PW - 110), 66, y + 14);
      x.fillStyle = COL.sub; x.font = '400 21px system-ui'; x.fillText(fit(x, it.sub || '', PW - 110), 66, y + 44);
      y += 70;
    });
  }
  rec.tex.needsUpdate = true;
}
function fit(x, s, w) { s = String(s == null ? '' : s); if (x.measureText(s).width <= w) return s; while (s.length > 1 && x.measureText(s + '…').width > w) s = s.slice(0, -1); return s + '…'; }
function renderPanels() {
  if (!S.panels) return;
  const byId = Object.fromEntries(S.panels.panels.map(p => [p.id, p]));
  for (const id of S.panelSel) { const p = byId[id]; if (p) drawPanel(ensurePanel(id), p); }
  layoutPanels();
  S.counts.panels = S.panelSel.filter(id => byId[id]).length;
}

// ---------------------------------------------------------------------------------------------- the menu (choose layers and dashboards)
const MW = 900, MH = 1420;
const menuCanvas = document.createElement('canvas'); menuCanvas.width = MW; menuCanvas.height = MH;
const menuTex = new THREE.CanvasTexture(menuCanvas); menuTex.colorSpace = THREE.SRGBColorSpace;
const MENU_W = 0.46, MENU_H = MENU_W * MH / MW;
const menu = new THREE.Mesh(new THREE.PlaneGeometry(MENU_W, MENU_H), new THREE.MeshBasicMaterial({ map: menuTex, transparent: true, side: THREE.DoubleSide }));
menu.position.set(-0.7, 1.15, -0.55); menu.lookAt(0, 1.5, 0.3); menu.userData = { kind: 'menu' };
scene.add(menu);
let hits = [];
function drawMenu() {
  const x = menuCanvas.getContext('2d'); hits = [];
  x.clearRect(0, 0, MW, MH);
  x.fillStyle = 'rgba(9,22,31,0.94)'; roundRect(x, 0, 0, MW, MH, 30); x.fill();
  x.fillStyle = COL.brand; roundRect(x, 0, 0, MW, 96, 30); x.fill(); x.fillRect(0, 60, MW, 36);
  x.fillStyle = '#fff'; x.font = '700 42px system-ui'; x.textBaseline = 'middle'; x.fillText('AeraGuard · Quest 3D', 28, 48);
  const age = S.liveAt ? (Date.now() - S.liveAt) / 1000 : null;
  const live = S.live && S.live.hub;
  x.font = '400 24px system-ui'; x.fillStyle = S.err ? '#F1948A' : COL.sub;
  x.fillText(S.err ? fit(x, S.err, MW - 56) : `${S.scene ? S.scene.site.name : '...'}  ·  ${live ? (live.demo ? 'DEMO hub' : 'hub ' + live.link) : '-'}  ·  live ${age == null ? '-' : age.toFixed(1) + ' s ago'}`, 28, 124);
  let y = 166;
  const btn = (label, bx, by, bw, on, action, tone) => {
    x.fillStyle = on ? (tone || COL.brand) : 'rgba(255,255,255,0.08)'; roundRect(x, bx, by, bw, 50, 12); x.fill();
    x.fillStyle = on ? '#fff' : COL.text; x.font = '600 22px system-ui'; x.fillText(fit(x, label, bw - 20), bx + 14, by + 26);
    hits.push({ x: bx, y: by, w: bw, h: 50, action });
  };
  x.fillStyle = COL.sub; x.font = '700 22px system-ui'; x.fillText('MAP LAYERS', 28, y); y += 22;
  const layers = S.scene ? S.scene.layers : [];
  let gName = '';
  const colW = (MW - 56 - 12) / 2; let col = 0;
  for (const l of layers) {
    if (l.group !== gName) { if (col) { y += 58; col = 0; } gName = l.group; x.fillStyle = COL.sub; x.font = '400 20px system-ui'; x.fillText(gName, 28, y + 16); y += 30; }
    btn(l.label, 28 + col * (colW + 12), y, colW, S.layers.has(l.id), { type: 'layer', id: l.id });
    col = 1 - col; if (!col) y += 58;
  }
  if (col) y += 58;
  y += 10; x.fillStyle = COL.sub; x.font = '700 22px system-ui'; x.fillText(`DASHBOARDS (up to 8, ${S.panelSel.length} shown)`, 28, y); y += 22; col = 0;
  for (const p of (S.panels ? S.panels.catalogue : [])) {
    btn(p.title, 28 + col * (colW + 12), y, colW, S.panelSel.includes(p.id), { type: 'panel', id: p.id });
    col = 1 - col; if (!col) y += 58;
  }
  if (col) y += 58;
  y += 10; const w3 = (MW - 56 - 24) / 3;
  btn(S.replay ? 'Pause path replay' : 'Replay planned path', 28, y, w3, S.replay, { type: 'replay' }, COL.plan);
  btn(`Heights x${S.exag}`, 28 + w3 + 12, y, w3, false, { type: 'exag' });
  btn('Reset table', 28 + 2 * (w3 + 12), y, w3, false, { type: 'reset' });
  menuTex.needsUpdate = true;
}
function act(a) {
  if (!a) return;
  if (a.type === 'layer') { S.layers.has(a.id) ? S.layers.delete(a.id) : S.layers.add(a.id); applyLayers(); }
  else if (a.type === 'panel') {
    const i = S.panelSel.indexOf(a.id);
    if (i >= 0) { S.panelSel.splice(i, 1); if (S.focus === a.id) S.focus = null; } else if (S.panelSel.length < 8) S.panelSel.push(a.id);
    renderPanels();
  } else if (a.type === 'replay') { S.replay = !S.replay; }
  else if (a.type === 'exag') { S.exag = S.exag >= 4 ? 1 : S.exag * 2; applyExag(); }
  else if (a.type === 'none') { layoutPanels(); }
  else if (a.type === 'reset') { table.rotation.set(0, 0, 0); table.scale.setScalar(1); S.focus = null; layoutPanels(); }
  savePrefs(); drawMenu();
}
window.__agAct = act;  // for the browser test

// ---------------------------------------------------------------------------------------------- picking (mouse and controllers)
const ray = new THREE.Raycaster();
function pick(origin, dir) {
  ray.set(origin, dir);
  const targets = [menu, ...[...panelMeshes.values()].filter(r => r.mesh.visible).map(r => r.mesh)];
  const h = ray.intersectObjects(targets, false)[0];
  if (!h) return null;
  if (h.object === menu) {
    const px = h.uv.x * MW, py = (1 - h.uv.y) * MH;
    const b = hits.find(q => px >= q.x && px <= q.x + q.w && py >= q.y && py <= q.y + q.h);
    return b ? b.action : { type: 'none' };
  }
  return { type: 'focus', id: h.object.userData.id };
}
function doPick(a) {
  if (!a) return;
  if (a.type === 'focus') { S.focus = S.focus === a.id ? null : a.id; layoutPanels(); return; }
  act(a);
}
let downAt = null;
canvas.addEventListener('pointerdown', ev => { downAt = [ev.clientX, ev.clientY]; });
canvas.addEventListener('click', ev => {
  if (downAt && Math.hypot(ev.clientX - downAt[0], ev.clientY - downAt[1]) > 6) return;   // that was a drag
  const m = new THREE.Vector2((ev.clientX / window.innerWidth) * 2 - 1, -(ev.clientY / window.innerHeight) * 2 + 1);
  ray.setFromCamera(m, camera); doPick(pick(ray.ray.origin.clone(), ray.ray.direction.clone()));
});

// controllers: trigger/pinch = select; grip = turn the table; thumbstick: x turns, y zooms
const ctrls = [];
for (let i = 0; i < 2; i++) {
  const c = renderer.xr.getController(i);
  const g = new THREE.BufferGeometry().setFromPoints([new THREE.Vector3(0, 0, 0), new THREE.Vector3(0, 0, -1.5)]);
  const line = new THREE.Line(g, new THREE.LineBasicMaterial({ color: 0x5DE0C9 })); c.add(line);
  c.addEventListener('select', () => {
    const o = new THREE.Vector3(), q = new THREE.Quaternion(); c.getWorldPosition(o); c.getWorldQuaternion(q);
    doPick(pick(o, new THREE.Vector3(0, 0, -1).applyQuaternion(q)));
  });
  c.addEventListener('squeezestart', () => { c.userData.grip = true; c.userData.yaw0 = yawOf(c); c.userData.rot0 = table.rotation.y; });
  c.addEventListener('squeezeend', () => { c.userData.grip = false; });
  scene.add(c); ctrls.push(c);
}
function yawOf(obj) { const q = new THREE.Quaternion(); obj.getWorldQuaternion(q); const e = new THREE.Euler().setFromQuaternion(q, 'YXZ'); return e.y; }

// ---------------------------------------------------------------------------------------------- XR session
const status = document.getElementById('status');
async function setupXR() {
  if (!navigator.xr) { document.getElementById('enter-ar').title = document.getElementById('enter-vr').title = 'WebXR needs the Quest Browser over HTTPS'; return; }
  for (const [mode, id] of [['immersive-ar', 'enter-ar'], ['immersive-vr', 'enter-vr']]) {
    let ok = false; try { ok = await navigator.xr.isSessionSupported(mode); } catch (e) { ok = false; }
    const b = document.getElementById(id); b.disabled = !ok;
    b.onclick = async () => {
      try {
        const s = await navigator.xr.requestSession(mode, { requiredFeatures: ['local-floor'], optionalFeatures: ['hand-tracking'] });
        S.mode = mode; scene.background = mode === 'immersive-ar' ? null : BG; room.visible = mode !== 'immersive-ar';
        await renderer.xr.setSession(s);
        s.addEventListener('end', () => { S.mode = 'desktop'; scene.background = BG; room.visible = true; });
      } catch (e) { setStatus('Could not start ' + mode + ': ' + e.message, true); }
    };
  }
}
setupXR();

// ---------------------------------------------------------------------------------------------- polling
function setStatus(t, bad) { status.textContent = t; status.className = bad ? 'bad' : ''; S.err = bad ? t : ''; }
async function pollScene() {
  try {
    const sc = await getJSON(SRC.scene);
    if (!S.scene || sc.version !== S.scene.version) {
      const first = !S.scene; S.scene = sc;
      if (first) {
        const pr = loadPrefs();
        const keep = pr && pr.layers;
        S.layers = new Set(keep ? pr.layers : sc.options.layers); S.exag = (pr && pr.exag) || sc.options.exaggeration || 2;
        S.replaySpeed = sc.options.replay_speed || 4;
        if (pr && pr.panels) S.panelSel = pr.panels;
      }
      buildScene(sc); if (S.live) buildLive(S.live); drawMenu();
    }
  } catch (e) { setStatus(e.message, true); }
}
async function pollLive() {
  try { const lv = await getJSON(SRC.live); S.live = lv; S.liveAt = Date.now(); if (S.scene) buildLive(lv);
        setStatus(`${S.scene ? S.scene.site.name : ''} · ${lv.hub.demo ? 'DEMO hub' : 'hub ' + lv.hub.link} · ${lv.tracks.length} tracks${lv.drone ? ' · test drone ' + lv.drone.mode : ''}`); }
  catch (e) { setStatus(e.message, true); }
}
async function pollPanels() {
  try {
    const p = await getJSON(SRC.panels); const first = !S.panels; S.panels = p;
    if (first && !S.panelSel.length) S.panelSel = (p.selected || p.panels.map(q => q.id)).slice(0, 8);
    renderPanels(); drawMenu();
  } catch (e) { setStatus(e.message, true); }
}
(async () => { await pollScene(); await pollPanels(); await pollLive(); })();
setInterval(pollLive, 1000); setInterval(pollPanels, 2500); setInterval(pollScene, 8000); setInterval(drawMenu, 1000);

// ---------------------------------------------------------------------------------------------- loop
const clock = new THREE.Clock();
function frame() {
  const dt = Math.min(0.1, clock.getDelta()), t = clock.elapsedTime;
  if (S.mode === 'desktop') controls.update();
  // grip turns the table; thumbstick turns and zooms
  for (const c of ctrls) if (c.userData.grip) table.rotation.y = c.userData.rot0 + (yawOf(c) - c.userData.yaw0) * 1.5;
  const sess = renderer.xr.getSession();
  if (sess) for (const src of sess.inputSources) {
    const ax = src.gamepad && src.gamepad.axes; if (!ax || ax.length < 4) continue;
    if (Math.abs(ax[2]) > 0.2) table.rotation.y -= ax[2] * dt * 1.2;
    if (Math.abs(ax[3]) > 0.2) table.scale.setScalar(Math.max(0.5, Math.min(4, table.scale.x * (1 - ax[3] * dt))));
  }
  if (L.alerts) L.alerts.children.forEach(o => { if (o.userData.pulse) { const s = 1 + 0.35 * Math.sin(t * 6); o.scale.set(s, s, s); } });
  if (ghost && S.scene && S.scene.plan) {
    const sm = S.scene.plan.samples, T = sm[sm.length - 1][0];
    ghost.visible = S.replay;
    if (S.replay && T > 0) {
      S.replayT = (S.replayT + dt * S.replaySpeed) % T;
      let i = 0; while (i < sm.length - 2 && sm[i + 1][0] < S.replayT) i++;
      const a = sm[i], b = sm[i + 1], f = Math.max(0, Math.min(1, (S.replayT - a[0]) / Math.max(1e-6, b[0] - a[0])));
      ghost.position.copy(v3(a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f));
      if (Math.hypot(b[1] - a[1], b[2] - a[2]) > 0.05) ghost.rotation.y = -Math.atan2(b[1] - a[1], b[2] - a[2]);   // heading from north, clockwise
    }
  }
  renderer.render(scene, camera);
}
renderer.setAnimationLoop(frame);
window.addEventListener('resize', () => { camera.aspect = window.innerWidth / window.innerHeight; camera.updateProjectionMatrix(); renderer.setSize(window.innerWidth, window.innerHeight); });
