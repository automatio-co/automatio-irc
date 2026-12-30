import json
from http.server import BaseHTTPRequestHandler, HTTPServer

polls = {}


class Fake(BaseHTTPRequestHandler):
    def send(self, code, body):
        data = json.dumps(body, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def allowed(self):
        if self.headers.get("Authorization") == "Bearer good-key":
            return True
        self.send(401, {"success": False, "error": "Invalid API key"})
        return False

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
        if not self.allowed():
            return
        if self.path == "/api/v1/tools/web_search":
            self.send(200, {"success": True, "data": {"results": [
                {"title": "Found 100% of " + body["query"] + " \x1b[31mred", "url": "https://example.com/a"}]}})
        elif self.path == "/api/v1/tools/web_read_url":
            self.send(200, {"success": True, "data": {"title": "PageTitle", "content": "page body of " + body["url"]}})
        else:
            assert body["idempotencyKey"]
            polls["j1"] = 0
            self.send(202, {"jobId": "j1"})

    def do_GET(self):
        if not self.allowed():
            return
        polls["j1"] += 1
        if polls["j1"] < 2:
            self.send(200, {"status": "running"})
        else:
            self.send(200, {"status": "completed", "result": "TASK-DONE-é"})


HTTPServer(("127.0.0.1", 8765), Fake).serve_forever()
