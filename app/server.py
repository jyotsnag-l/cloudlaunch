"""CloudLaunch: a small web app with a visit counter stored in a database."""
import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

VERSION = os.getenv("APP_VERSION", "local")
SERVER = os.getenv("SERVER_NAME", "my-laptop")


def count_visit():
    """Add one visit and return the total, or a message if there is no database."""
    host = os.getenv("DB_HOST")
    if not host:
        return "no database"
    try:
        import boto3
        import psycopg

        secrets = boto3.client("secretsmanager", region_name=os.environ["REGION"])
        secret = json.loads(
            secrets.get_secret_value(SecretId=os.environ["DB_SECRET_ARN"])["SecretString"])
        with psycopg.connect(host=host, dbname="cloudlaunch", user=secret["username"],
                             password=secret["password"], sslmode="require",
                             connect_timeout=3) as db:
            db.execute("CREATE TABLE IF NOT EXISTS visits (id serial PRIMARY KEY)")
            db.execute("INSERT INTO visits DEFAULT VALUES")
            return str(db.execute("SELECT count(*) FROM visits").fetchone()[0])
    except Exception as error:
        print(f"Database error: {error}", flush=True)
        return "database unavailable"


def route(path):
    """Return (status code, content type, body) for a request path."""
    if path == "/":
        html = (f"<h1>CloudLaunch is live on AWS</h1>"
                f"<p>Version: {VERSION}</p><p>Served by: {SERVER}</p>"
                f"<p>Visits: {count_visit()}</p>")
        return 200, "text/html", html
    if path == "/health":
        # Does not check the database, so a database fault does not remove every server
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
