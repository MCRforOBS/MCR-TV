"""A pretend MCR | Core for screenshots: answers /screens.json only."""
import http.server
import json

LIST = {
    "v": 1,
    "id": "fake",
    "studio": "Riverside Studio",
    "screens": [
        {"id": "lobby", "name": "Lobby TV", "on": True},
        {"id": "green-room", "name": "Green room", "on": True},
        {"id": "overflow", "name": "Overflow hall", "on": False},
    ],
}


class Door(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        ok = self.path == "/screens.json"
        body = json.dumps(LIST).encode() if ok else b""
        self.send_response(200 if ok else 404)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *_):
        pass


http.server.ThreadingHTTPServer(("127.0.0.1", 8880), Door).serve_forever()
