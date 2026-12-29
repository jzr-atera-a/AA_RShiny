# tests/stub_server.py - fake fal.ai and Gemini endpoints for tests/test_http.R (local only).
import http.server, json, sys, base64

PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8766
BASE = f"http://127.0.0.1:{PORT}"
state = {"posts": {}, "polls": {}, "uploads": {}, "file_polls": 0}

class H(http.server.BaseHTTPRequestHandler):
    def _send(self, code, obj=None, raw=None, ctype="application/json"):
        data = raw if raw is not None else json.dumps(obj).encode()
        self.send_response(code); self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data)

    def _body(self):
        n = int(self.headers.get("Content-Length", 0)); return self.rfile.read(n) if n else b""

    def do_PUT(self):
        state["uploads"][self.path] = self._body(); self._send(200, {})

    def do_POST(self):
        raw = self._body(); body = json.loads(raw or b"{}")
        p = self.path.split("?")[0]
        state["posts"][p] = {"body": body, "auth": self.headers.get("Authorization"), "goog": self.headers.get("x-goog-api-key")}
        if p.startswith("/storage/upload/initiate"):
            if self.headers.get("Authorization") != "Key f": return self._send(401, {"detail": "bad key"})
            return self._send(200, {"upload_url": f"{BASE}/upload/1", "file_url": f"{BASE}/cdn/1.png"})
        if p.startswith("/v1beta/interactions"):
            if self.headers.get("x-goog-api-key") != "g": return self._send(403, {"error": {"message": "API key not valid"}})
            if isinstance(body.get("input"), list):   # image-to-video -> uri delivery
                return self._send(200, {"id": "i2", "status": "completed", "steps": [
                    {"type": "model_output", "content": [{"type": "video", "mime_type": "video/mp4", "uri": f"{BASE}/v1beta/files/F1"}]}]})
            return self._send(200, {"id": "i1", "status": "completed", "steps": [
                {"type": "model_output", "content": [{"type": "video", "mime_type": "video/mp4",
                  "data": base64.b64encode(b"OMNIDATA").decode()}]}]})
        if p.startswith("/v1beta/models/") and p.endswith(":generateContent"):
            if self.headers.get("x-goog-api-key") != "g": return self._send(403, {"error": {"message": "API key not valid"}})
            gc = body.get("generationConfig", {})
            if "oldapi" in p and "responseFormat" in gc:
                return self._send(400, {"error": {"message": "Invalid JSON payload received. Unknown name \"responseFormat\" at 'generation_config'"}})
            if "image" in p:
                return self._send(200, {"candidates": [{"content": {"parts": [
                    {"thought": True, "inlineData": {"mimeType": "image/png", "data": base64.b64encode(b"DRAFT").decode()}},
                    {"text": "here you go"},
                    {"inlineData": {"mimeType": "image/png", "data": base64.b64encode(b"NBIMAGE").decode()}}]}}]})
            return self._send(200, {"candidates": [{"content": {"parts": [{"text": '{"title":"T","character":"C","shots":[{"shot":1,"duration":5,"camera":"c","action":"a","prompt":"p"}]}'}]}}],
                                    "usageMetadata": {"promptTokenCount": 100, "candidatesTokenCount": 50}})
        if p.startswith("/v1/text-to-speech/"):
            if self.headers.get("xi-api-key") != "e": return self._send(401, {"detail": {"status": "invalid_api_key", "message": "Invalid API key"}})
            return self._send(200, raw=b"ID3MP3DATA", ctype="audio/mpeg")
        if p.startswith("/fal-ai/"):
            if self.headers.get("Authorization") != "Key f": return self._send(401, {"detail": "bad key"})
            if "bad" in json.dumps(body): return self._send(422, {"detail": [{"msg": "prompt rejected"}]})
            rid = str(len(state["posts"]))
            state["polls"][rid] = 0
            return self._send(200, {"request_id": rid, "status_url": f"{BASE}/status/{rid}", "response_url": f"{BASE}/result/{rid}"})
        self._send(404, {"error": {"message": "unknown path " + p}})

    def do_GET(self):
        p = self.path.split("?")[0]
        if p == "/last": return self._send(200, state["posts"])
        if p.startswith("/status/"):
            rid = p.split("/")[-1]; state["polls"][rid] = state["polls"].get(rid, 0) + 1
            return self._send(200, {"status": "IN_PROGRESS" if state["polls"][rid] < 2 else "COMPLETED"})
        if p.startswith("/result/"):
            return self._send(200, {"video": {"url": f"{BASE}/video.mp4", "content_type": "video/mp4"}})
        if p == "/video.mp4": return self._send(200, raw=b"FALVIDEO", ctype="video/mp4")
        if p == "/v1beta/files/F1":
            state["file_polls"] += 1
            return self._send(200, {"name": "files/F1", "state": "PROCESSING" if state["file_polls"] < 2 else "ACTIVE"})
        if p == "/v1beta/files/F1:download": return self._send(200, raw=b"OMNIURIDATA", ctype="video/mp4")
        self._send(404, {"error": {"message": "unknown path " + p}})

    def log_message(self, *a): pass

http.server.ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()
