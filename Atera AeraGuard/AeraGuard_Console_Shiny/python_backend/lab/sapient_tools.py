"""SAPIENT (BSI Flex 335 v2.0) tools for the AeraGuard console.

Builds Registration, StatusReport, DetectionReport and Alert messages from the console's sensors and detections,
checks them against the rules the Dstl SAPIENT Test Harness applies, frames them for TCP (4-byte little-endian
length, then the protobuf bytes, as SocketCommsCommon.SendPacket in the harness), and sends them to a fusion node or
the harness, reading the RegistrationAck.

Uses the official Dstl proto files (Apache-2.0, python_backend/sapient/proto). The validator reads the schema's own
field options (is_mandatory, is_ulid, is_uuid) and adds the harness's extra rules (FluentValidation validators in
BSI-Flex-335-v2-Test-Harness/SapientServices/Data/Validation): ICD version string, confidence scalars 0..1, the
classification taxonomy, location XOR range-bearing, enums not UNSPECIFIED, a content in every message.
"""
from __future__ import annotations

import os
import secrets
import socket
import struct
import subprocess
import sys
import time
import uuid
from pathlib import Path

HERE = Path(__file__).resolve().parent
SAP = HERE.parent / "sapient"
GEN = SAP / "gen"
PROTO = SAP / "proto"
ICD_VERSION = "BSI Flex 335 v2.0"
NAMESPACE = uuid.UUID("6b1e3c52-6d0f-4d5e-9b0a-4a6572614775")  # AeraGuard: stable node ids per site and sensor

# Taxonomy accepted by the harness (CommonValidator.Classifications); compared case-insensitively.
TAXONOMY = {
    "unknown": [], "human": ["male", "female"], "animal": ["bird", "horse", "other"],
    "fixed object": ["building", "fixed tower/mast", "road", "bridge", "dam", "street furniture", "natural feature", "other"],
    "equipment": ["rf transmitter", "weapon", "passive sensor", "other"],
    "land vehicle": ["tracked", ">2 wheels - heavy", ">2 wheels - medium", ">2 wheels - light", "2 wheels"],
    "sea vessel": ["large ship", "small boat", "submarine"],
    "air vehicle": ["manned rotary wing", "manned fixed wing", "uav rotary wing", "uav fixed wing", "uas control station"],
}
# Our classes -> SAPIENT class / sub-class.
CLASS_MAP = {"multirotor": ("Air Vehicle", "UAV Rotary Wing"), "drone": ("Air Vehicle", "UAV Rotary Wing"),
             "fixed_wing": ("Air Vehicle", "UAV Fixed Wing"), "bird": ("Animal", "Bird"), "person": ("Human", None),
             "unknown": ("Unknown", None)}
NODE_TYPES = {"camera": "NODE_TYPE_CAMERA", "acoustic": "NODE_TYPE_ACOUSTIC", "radar": "NODE_TYPE_RADAR",
              "rf": "NODE_TYPE_PASSIVE_RF", "rfDetector": "NODE_TYPE_PASSIVE_RF", "fusion": "NODE_TYPE_OTHER"}


# ---------------------------------------------------------------- generated code

def _ensure_generated():
    """Imports the generated _pb2 modules, regenerating them with grpc_tools if missing or incompatible."""
    if str(GEN) not in sys.path:
        sys.path.insert(0, str(GEN))
    try:
        from sapient_msg.bsi_flex_335_v2_0 import sapient_message_pb2  # noqa: F401
        return
    except Exception:
        pass
    try:
        from grpc_tools import protoc  # type: ignore
    except ImportError as e:
        raise RuntimeError("SAPIENT code not generated and grpcio-tools is missing: pip install grpcio-tools") from e
    GEN.mkdir(parents=True, exist_ok=True)
    files = [str(p.relative_to(PROTO)) for p in (PROTO / "sapient_msg").rglob("*.proto")]
    import grpc_tools
    inc = str(Path(grpc_tools.__file__).parent / "_proto")
    rc = protoc.main(["protoc", f"-I{PROTO}", f"-I{inc}", f"--python_out={GEN}", *files])
    if rc != 0:
        raise RuntimeError(f"protoc failed ({rc})")
    for k in [m for m in sys.modules if m.startswith("sapient_msg")]:
        del sys.modules[k]


def pb():
    _ensure_generated()
    from sapient_msg import proto_options_pb2 as po
    from sapient_msg.bsi_flex_335_v2_0 import (alert_pb2, detection_report_pb2, location_pb2, range_bearing_pb2,
                                               registration_ack_pb2, registration_pb2, sapient_message_pb2,
                                               status_report_pb2, task_ack_pb2, task_pb2)
    return dict(po=po, sm=sapient_message_pb2, reg=registration_pb2, st=status_report_pb2, det=detection_report_pb2,
                alert=alert_pb2, loc=location_pb2, rb=range_bearing_pb2, ack=registration_ack_pb2, task=task_pb2,
                task_ack=task_ack_pb2)


def build_task(destination: str, control: str = "start", request: str | None = None, detection_threshold: str | None = None,
               mode: str | None = None, look_at: tuple | None = None, t: float | None = None):
    """A Task to one node (the harness and the fusion hub task nodes this way)."""
    P = pb(); T = P["task"].Task; t = time.time() if t is None else t
    k = T(); k.task_id = new_ulid(t); k.task_name = "AeraGuard harness task"
    k.control = T.Control.Value("CONTROL_" + control.upper())
    lv = {"low": "DISCRETE_THRESHOLD_LOW", "medium": "DISCRETE_THRESHOLD_MEDIUM", "high": "DISCRETE_THRESHOLD_HIGH"}
    if request is not None:
        k.command.request = request
    elif detection_threshold is not None:
        k.command.detection_threshold = T.DiscreteThreshold.Value(lv[detection_threshold])
    elif mode is not None:
        k.command.mode_change = mode
    elif look_at is not None:
        loc = k.command.look_at.location_list.locations.add()
        loc.x, loc.y = float(look_at[1]), float(look_at[0])
        loc.coordinate_system = P["loc"].LocationCoordinateSystem.Value("LOCATION_COORDINATE_SYSTEM_LAT_LNG_DEG_M")
        loc.datum = P["loc"].LocationDatum.Value("LOCATION_DATUM_WGS84_E")
    return _wrap(str(uuid.uuid4()), t, "task", k, destination=destination)


def registration_ack(accepted: bool, reasons: list, destination: str):
    a = pb()["ack"].RegistrationAck(); a.acceptance = bool(accepted); a.ack_response_reason.extend(list(reasons)[:5] or ["Registered"])
    return _wrap(str(uuid.uuid4()), time.time(), "registration_ack", a, destination=destination)


def build_task_ack(task_id: str, status: str, reasons: list, node_id: str, t: float | None = None):
    P = pb(); A = P["task_ack"].TaskAck
    a = A(); a.task_id = task_id; a.task_status = A.TaskStatus.Value("TASK_STATUS_" + status.upper()); a.reason.extend(reasons[:5])
    return _wrap(node_id, time.time() if t is None else t, "task_ack", a)


# ---------------------------------------------------------------- ids

_CROCK = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"


def new_ulid(t: float | None = None) -> str:
    ms = int((time.time() if t is None else t) * 1000) & ((1 << 48) - 1)
    n = (ms << 80) | int.from_bytes(secrets.token_bytes(10), "big")
    return "".join(_CROCK[(n >> (5 * i)) & 31] for i in range(25, -1, -1))


def is_ulid(s: str) -> bool:
    s = (s or "").upper()
    return len(s) == 26 and all(c in _CROCK for c in s) and s[0] in "01234567"


def is_uuid(s: str) -> bool:
    try:
        uuid.UUID(s)
        return True
    except Exception:
        return False


def node_uuid(site_id: str, sensor_id: str) -> str:
    return str(uuid.uuid5(NAMESPACE, f"{site_id}/{sensor_id}"))


def object_ulid(site_id: str, track_id: str) -> str:
    """Stable ULID-shaped id per track (same track -> same object_id across reports)."""
    h = uuid.uuid5(NAMESPACE, f"obj/{site_id}/{track_id}").int
    n = (int(1_700_000_000_000) << 80) | (h & ((1 << 80) - 1))
    return "".join(_CROCK[(n >> (5 * i)) & 31] for i in range(25, -1, -1))


# ---------------------------------------------------------------- builders

def _ts(msg_ts, t: float):
    msg_ts.seconds = int(t)
    msg_ts.nanos = int((t - int(t)) * 1e9)


def _wrap(node_id: str, t: float, field: str, content, destination: str | None = None):
    m = pb()["sm"].SapientMessage()
    _ts(m.timestamp, t)
    m.node_id = node_id
    if destination:
        m.destination_id = destination
    getattr(m, field).CopyFrom(content)
    return m


def build_registration(sensor: dict, site_id: str, t: float | None = None):
    """sensor: {id, name, type (camera|acoustic|radar|rf), range_m, fov_deg, manufacturer, model, software}."""
    P = pb(); R = P["reg"].Registration; t = time.time() if t is None else t
    r = R()
    nd = r.node_definition.add()
    nd.node_type = R.NodeType.Value(NODE_TYPES.get(sensor.get("type", "camera"), "NODE_TYPE_OTHER"))
    nd.node_sub_type.append({"camera": "Daylight and thermal camera, YOLO detector", "acoustic": "UMA-16 microphone array",
                             "radar": "FMCW radar", "rf": "RF detector"}.get(sensor.get("type", ""), "Sensor"))
    r.icd_version = ICD_VERSION
    r.name = f"AeraGuard {sensor.get('name', sensor['id'])}"
    r.short_name = str(sensor["id"])[:16]
    c = r.capabilities.add(); c.category = "Detection"; c.type = "Range"; c.value = str(sensor.get("range_m", 200)); c.units = "m"
    c = r.capabilities.add(); c.category = "Detection"; c.type = "Field of view"; c.value = str(sensor.get("fov_deg", 360)); c.units = "deg"
    sd = r.status_definition
    sd.status_interval.units = R.TimeUnits.Value("TIME_UNITS_SECONDS"); sd.status_interval.value = float(sensor.get("status_interval_s", 5))
    sd.location_definition.location_units = P["loc"].LocationCoordinateSystem.Value("LOCATION_COORDINATE_SYSTEM_LAT_LNG_DEG_M")
    sd.location_definition.location_datum = P["loc"].LocationDatum.Value("LOCATION_DATUM_WGS84_E")
    srp = sd.status_report.add(); srp.category = R.StatusReportCategory.Value("STATUS_REPORT_CATEGORY_STATUS"); srp.type = "Health"
    md = r.mode_definition.add()
    md.mode_name = "Default"; md.mode_type = R.ModeType.Value("MODE_TYPE_DEFAULT")
    md.mode_description = "Continuous drone and bird detection"
    md.settle_time.units = R.TimeUnits.Value("TIME_UNITS_SECONDS"); md.settle_time.value = 5.0
    md.maximum_latency.units = R.TimeUnits.Value("TIME_UNITS_MILLISECONDS"); md.maximum_latency.value = 500.0
    dd = md.detection_definition.add()
    if sensor.get("type") == "acoustic":
        dd.location_type.range_bearing_units = P["rb"].RangeBearingCoordinateSystem.Value("RANGE_BEARING_COORDINATE_SYSTEM_DEGREES_M")
        dd.location_type.range_bearing_datum = P["rb"].RangeBearingDatum.Value("RANGE_BEARING_DATUM_TRUE")
    else:
        dd.location_type.location_units = P["loc"].LocationCoordinateSystem.Value("LOCATION_COORDINATE_SYSTEM_LAT_LNG_DEG_M")
        dd.location_type.location_datum = P["loc"].LocationDatum.Value("LOCATION_DATUM_WGS84_E")
    for cls in ("Air Vehicle", "Animal"):
        cd = dd.detection_class_definition.add()
        cdef = cd.class_definition.add(); cdef.type = cls
    md.task.concurrent_tasks = 1
    rd = md.task.region_definition
    rd.region_type.append(R.RegionType.Value("REGION_TYPE_AREA_OF_INTEREST"))
    ra = rd.region_area.add()
    ra.location_units = P["loc"].LocationCoordinateSystem.Value("LOCATION_COORDINATE_SYSTEM_LAT_LNG_DEG_M")
    ra.location_datum = P["loc"].LocationDatum.Value("LOCATION_DATUM_WGS84_E")
    cfg = r.config_data.add()
    cfg.manufacturer = sensor.get("manufacturer", "Atera Analytics")
    cfg.model = sensor.get("model", f"AeraGuard {sensor.get('type', 'sensor')} node")
    cfg.software_version = sensor.get("software", "aeraguard-1.3")
    return _wrap(node_uuid(site_id, sensor["id"]), t, "registration", r)


def build_status(sensor: dict, site_id: str, t: float | None = None, first: bool = False, ok: bool = True):
    P = pb(); S = P["st"].StatusReport; t = time.time() if t is None else t
    s = S()
    s.report_id = new_ulid(t)
    s.system = S.System.Value("SYSTEM_OK" if ok else "SYSTEM_WARNING")
    s.info = S.Info.Value("INFO_NEW" if first else "INFO_UNCHANGED")
    s.mode = "Default"
    if "lat" in sensor and "lon" in sensor:
        s.node_location.x = float(sensor["lon"]); s.node_location.y = float(sensor["lat"]); s.node_location.z = float(sensor.get("height_m", 6))
        s.node_location.coordinate_system = P["loc"].LocationCoordinateSystem.Value("LOCATION_COORDINATE_SYSTEM_LAT_LNG_DEG_M")
        s.node_location.datum = P["loc"].LocationDatum.Value("LOCATION_DATUM_WGS84_E")
    st = s.status.add(); st.status_type = S.StatusType.Value("STATUS_TYPE_INTERNAL_FAULT") if not ok else S.StatusType.Value(_first_enum(S.StatusType, "STATUS_TYPE_"))
    st.status_level = S.StatusLevel.Value(_first_enum(S.StatusLevel, "STATUS_LEVEL_INFORMATION_STATUS") if ok else _first_enum(S.StatusLevel, "STATUS_LEVEL_WARNING_STATUS"))
    st.status_value = "OK" if ok else "Degraded"
    return _wrap(node_uuid(site_id, sensor["id"]), t, "status_report", s)


def _first_enum(enum, prefix):
    names = [v.name for v in enum.DESCRIPTOR.values if v.number != 0]
    for n in names:
        if n.startswith(prefix):
            return n
    return names[0]


def build_detection(det: dict, site_id: str, sensor: dict | None = None):
    """det: {time (epoch s), track, sensor, class, confidence, lat, lon, alt_m} or bearing-only
    {azimuth_deg, elevation_deg} for an acoustic node."""
    P = pb(); D = P["det"].DetectionReport
    d = D()
    t = float(det.get("time", time.time()))
    d.report_id = new_ulid(t)
    d.object_id = object_ulid(site_id, str(det.get("track", det.get("id", "x"))))
    if "azimuth_deg" in det:
        d.range_bearing.azimuth = float(det["azimuth_deg"])
        if det.get("elevation_deg") is not None:
            d.range_bearing.elevation = float(det["elevation_deg"])
        if det.get("range_m") is not None:
            d.range_bearing.range = float(det["range_m"])
        d.range_bearing.azimuth_error = float(det.get("azimuth_error_deg", 5))
        d.range_bearing.coordinate_system = P["rb"].RangeBearingCoordinateSystem.Value("RANGE_BEARING_COORDINATE_SYSTEM_DEGREES_M")
        d.range_bearing.datum = P["rb"].RangeBearingDatum.Value("RANGE_BEARING_DATUM_TRUE")
    else:
        d.location.x = float(det["lon"]); d.location.y = float(det["lat"])
        if det.get("alt_m") is not None:
            d.location.z = float(det["alt_m"])
        d.location.x_error = d.location.y_error = float(det.get("error_m", 5))
        d.location.coordinate_system = P["loc"].LocationCoordinateSystem.Value("LOCATION_COORDINATE_SYSTEM_LAT_LNG_DEG_M")
        d.location.datum = P["loc"].LocationDatum.Value("LOCATION_DATUM_WGS84_E")
    conf = max(0.0, min(1.0, float(det.get("confidence", 0.5))))
    d.detection_confidence = conf
    cls, sub = CLASS_MAP.get(str(det.get("class", "unknown")).lower(), ("Unknown", None))
    c = d.classification.add(); c.type = cls; c.confidence = conf
    if sub:
        s = c.sub_class.add(); s.type = sub; s.level = 1; s.confidence = conf
    ti = d.track_info.add(); ti.type = "track"; ti.value = str(det.get("track", ""))
    sid = det.get("sensor") or (sensor or {}).get("id", "hub")
    return _wrap(node_uuid(site_id, sid), t, "detection_report", d)


def build_alert(alert: dict, site_id: str, node: str = "hub"):
    P = pb(); A = P["alert"].Alert
    a = A()
    t = float(alert.get("time", time.time()))
    a.alert_id = new_ulid(t)
    a.alert_type = A.AlertType.Value("ALERT_TYPE_CRITICAL")
    a.status = A.AlertStatus.Value(_first_enum(A.AlertStatus, "ALERT_STATUS_ACTIVE"))
    a.description = str(alert.get("text", "Drone crossing"))[:500]
    if "lat" in alert:
        a.location.x = float(alert["lon"]); a.location.y = float(alert["lat"])
        a.location.coordinate_system = P["loc"].LocationCoordinateSystem.Value("LOCATION_COORDINATE_SYSTEM_LAT_LNG_DEG_M")
        a.location.datum = P["loc"].LocationDatum.Value("LOCATION_DATUM_WGS84_E")
    a.priority = A.DiscretePriority.Value(_first_enum(A.DiscretePriority, "DISCRETE_PRIORITY_HIGH"))
    a.confidence = max(0.0, min(1.0, float(alert.get("confidence", 0.8))))
    return _wrap(node_uuid(site_id, node), t, "alert", a)


# ---------------------------------------------------------------- validation

def _has(msg, f) -> bool:
    if f.is_repeated:
        return len(getattr(msg, f.name)) > 0
    if f.has_presence:
        return msg.HasField(f.name)
    v = getattr(msg, f.name)
    return v not in ("", 0, 0.0, False)


def _walk(msg, path, out):
    po = pb()["po"]
    for f in msg.DESCRIPTOR.fields:
        o = f.GetOptions().Extensions[po.field_options]
        p = f"{path}.{f.name}"
        present = _has(msg, f)
        if o.is_mandatory and not present:
            out.append(f"{p} is mandatory")
            continue
        if not present:
            continue
        vals = list(getattr(msg, f.name)) if f.is_repeated else [getattr(msg, f.name)]
        for i, v in enumerate(vals):
            pi = f"{p}[{i}]" if f.is_repeated else p
            if f.enum_type is not None and o.is_mandatory and int(v) == 0:
                out.append(f"{pi} must not be {f.enum_type.values_by_number[0].name}")
            if o.is_ulid and isinstance(v, str) and v and not is_ulid(v):
                out.append(f"{pi} is not a valid ULID ({v})")
            if o.is_uuid and isinstance(v, str) and v and not is_uuid(v):
                out.append(f"{pi} is not a valid UUID ({v})")
            if f.message_type is not None and not f.message_type.full_name.startswith("google."):
                _walk(v, pi, out)


def _scalar(v) -> bool:
    return 0.0 <= v <= 1.0


def validate(m) -> list[str]:
    """Problems with one SapientMessage (empty list = passes the harness's rules implemented here)."""
    out: list[str] = []
    which = m.WhichOneof("content")
    if which is None:
        out.append("SapientMessage has no content")
    _walk(m, "SapientMessage", out)
    if which == "registration":
        r = m.registration
        if r.icd_version != ICD_VERSION:
            out.append(f'Registration.icd_version must be "{ICD_VERSION}" (is "{r.icd_version}")')
        for i, md in enumerate(r.mode_definition):
            if not md.HasField("task"):
                out.append(f"Registration.mode_definition[{i}].task is mandatory")
            elif not md.task.HasField("concurrent_tasks"):
                out.append(f"Registration.mode_definition[{i}].task.concurrent_tasks is mandatory (harness rule)")
    if which == "detection_report":
        d = m.detection_report
        has_loc, has_rb = d.HasField("location"), d.HasField("range_bearing")
        if not (has_loc or has_rb):
            out.append("DetectionReport needs a location or a range_bearing")
        if has_loc and has_rb:
            out.append("DetectionReport must have either a location or a range_bearing, not both")
        if d.HasField("detection_confidence") and not _scalar(d.detection_confidence):
            out.append("DetectionReport.detection_confidence must be 0..1")
        for i, c in enumerate(d.classification):
            subs = TAXONOMY.get(c.type.strip().lower())
            if subs is None:
                out.append(f'DetectionReport.classification[{i}].type "{c.type}" is not in the SAPIENT taxonomy')
            for j, s in enumerate(c.sub_class):
                if subs is not None and s.level == 1 and s.type.strip().lower() not in subs:
                    out.append(f'DetectionReport.classification[{i}].sub_class[{j}] "{s.type}" is not a sub-class of "{c.type}"')
            if c.HasField("confidence") and not _scalar(c.confidence):
                out.append(f"DetectionReport.classification[{i}].confidence must be 0..1")
    if which == "task_ack":
        k = m.task_ack
        if k.task_status in (2, 4) and not list(k.reason):
            out.append("TaskAck.reason is mandatory when the task is rejected or failed")
    if which == "alert":
        a = m.alert
        for f in ("ranking", "confidence"):
            if a.HasField(f) and not _scalar(getattr(a, f)):
                out.append(f"Alert.{f} must be 0..1")
    return out


# ---------------------------------------------------------------- framing and transport

def frame(m) -> bytes:
    b = m.SerializeToString()
    return struct.pack("<I", len(b)) + b


def unframe(data: bytes):
    """Splits a byte stream into SapientMessages; returns (messages, leftover)."""
    S = pb()["sm"].SapientMessage
    out, i = [], 0
    while len(data) - i >= 4:
        n = struct.unpack_from("<I", data, i)[0]
        if n > 10_000_000:
            raise ValueError(f"frame length {n} is not plausible (wrong framing?)")
        if len(data) - i - 4 < n:
            break
        m = S(); m.ParseFromString(data[i + 4:i + 4 + n]); out.append(m)
        i += 4 + n
    return out, data[i:]


def send(host: str, port: int, messages: list, wait_s: float = 3.0, gap_s: float = 0.05) -> dict:
    """Sends messages in order (registration first) and collects what the far end returns."""
    received = []
    with socket.create_connection((host, int(port)), timeout=wait_s) as s:
        s.settimeout(0.2)
        buf = b""
        for m in messages:
            s.sendall(frame(m))
            time.sleep(gap_s)
            try:
                buf += s.recv(65536)
            except (socket.timeout, BlockingIOError):
                pass
        end = time.time() + wait_s
        while time.time() < end:
            try:
                chunk = s.recv(65536)
                if not chunk:
                    break
                buf += chunk
            except socket.timeout:
                if received or buf:
                    pass
            msgs, buf = unframe(buf)
            received += msgs
            if any(r.WhichOneof("content") == "registration_ack" for r in received) and time.time() > end - wait_s + 0.5:
                break
        msgs, buf = unframe(buf)
        received += msgs
    acks = [r.registration_ack for r in received if r.WhichOneof("content") == "registration_ack"]
    return {"sent": len(messages), "received": [r.WhichOneof("content") for r in received],
            "registration_accepted": (acks[0].acceptance if acks else None),
            "ack_reasons": (list(acks[0].ack_response_reason) if acks else [])}


class MockFusionNode:
    """A local fusion node for testing: validates every message it receives and answers registrations with a
    RegistrationAck (accepted only if the registration passes validate())."""

    def __init__(self, host="127.0.0.1", port=0):
        import threading
        self.srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        self.srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self.srv.bind((host, port)); self.srv.listen(4)
        self.port = self.srv.getsockname()[1]
        self.log: list[dict] = []
        self._stop = False
        self.t = threading.Thread(target=self._run, daemon=True); self.t.start()

    def _run(self):
        P = pb()
        self.srv.settimeout(0.3)
        while not self._stop:
            try:
                c, _ = self.srv.accept()
            except socket.timeout:
                continue
            except OSError:            # 1.9.2: the socket was closed by close(): stop quietly (it printed a thread traceback)
                return
            c.settimeout(0.3); buf = b""
            while not self._stop:
                try:
                    chunk = c.recv(65536)
                    if not chunk:
                        break
                    buf += chunk
                except socket.timeout:
                    continue
                except OSError:
                    break
                msgs, buf = unframe(buf)
                for m in msgs:
                    probs = validate(m)
                    self.log.append({"content": m.WhichOneof("content"), "problems": probs})
                    if m.WhichOneof("content") == "registration":
                        ack = P["ack"].RegistrationAck(); ack.acceptance = not probs
                        ack.ack_response_reason.extend(probs[:5] or ["Registered"])
                        reply = _wrap(str(uuid.uuid4()), time.time(), "registration_ack", ack, destination=m.node_id)
                        c.sendall(frame(reply))
            c.close()

    def close(self):
        self._stop = True
        self.t.join(1.0)
        try:
            self.srv.close()
        except Exception:
            pass


def to_dict(m) -> dict:
    from google.protobuf.json_format import MessageToDict
    return MessageToDict(m, preserving_proto_field_name=True)
