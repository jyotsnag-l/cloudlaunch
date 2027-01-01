"""CloudLaunch: a tiny web app with a home page and a health check."""
import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

VERSION = os.getenv("APP_VERSION", "local")
SERVER = os.getenv("SERVER_NAME", "my-laptop")


def route(path):
    """Return (status code, content type, body) for a request path."""
    if path == "/":
        html = (f"<h1>CloudLaunch is live on AWS</h1>"
                f"<p>Version: {VERSION}</p><p>Served by: {SERVER}</p>")
        return 200, "text/html", html
    if path == "/health":
        return 200, "application/json", json.dumps({"status": "ok", "version": VERSION})
    return 404, "text/plain", "Not found"


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        status, content_type, body = route(self.path)
        data = body.encode()
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


if __name__ == "__main__":
    print("Listening on port 8000", flush=True)
    ThreadingHTTPServer(("0.0.0.0", 8000), Handler).serve_forever()
