"""A pretend MCR | Core for the Mac build: lists screens, and passes a TV's
offer on to a MediaMTX on this computer the way Core does. The screen
"overflow" loses both sides' addresses, like a network that blocks low delay,
so the steady stream gets tried too."""
import http.server
import json
import urllib.error
import urllib.request

LIST = {
    "v": 1,
    "id": "fake",
    "studio": "Riverside Studio",
    "screens": [
        {"id": "lobby", "name": "Lobby TV", "on": True},
        {"id": "green-room", "name": "Green room", "on": True},
        {"id": "overflow", "name": "Overflow hall", "on": True},
        {"id": "studio-b", "name": "Studio B", "on": False},
    ],
}


def no_way(sdp):
    return b"".join(x for x in sdp.splitlines(True) if not x.startswith(b"a=candidate"))


class Door(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/screens.json":
            self.reply(200, json.dumps(LIST).encode())
        else:
            self.reply(200 if self.path.startswith("/ping") else 404)

    def do_POST(self):
        offer = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        _, screen, *_ = self.path.split("/")
        blocked = screen == "overflow"
        if blocked:
            offer = no_way(offer)
        ask = urllib.request.Request(
            f"http://127.0.0.1:8889/screen-{screen}/whep",
            data=offer,
            headers={"Content-Type": "application/sdp"},
        )
        try:
            with urllib.request.urlopen(ask, timeout=5) as r:
                self.reply(201, no_way(r.read()) if blocked else r.read())
        except urllib.error.HTTPError as e:
            self.reply(e.code)
        except OSError:
            self.reply(503)

    def reply(self, code, body=b""):
        print(self.command, self.path.split("?")[0], code, flush=True)
        self.send_response(code)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *_):
        pass


http.server.ThreadingHTTPServer(("0.0.0.0", 8880), Door).serve_forever()
