import json
import os
import signal
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

VERSION = os.getenv("APP_VERSION", "0.1.0")
MESSAGE = "readings-gitops-verified"
THRESHOLD = int(os.getenv("ALERT_THRESHOLD_C", "90"))


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path in ("/health/live", "/health/ready"):
            status, body = 200, {"status": "ok"}
        elif self.path == "/":
            status, body = 200, {"service": "readings", "version": VERSION, "message": MESSAGE,
                                 "alert_threshold_c": THRESHOLD}
        else:
            status, body = 404, {"error": "not_found"}
        payload = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)


def terminate(_signum, _frame):
    raise KeyboardInterrupt


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, terminate)
    signal.signal(signal.SIGINT, terminate)
    port = int(os.getenv("PORT", "8094"))
    with ThreadingHTTPServer(("0.0.0.0", port), Handler) as server:
        server.daemon_threads = False
        print(json.dumps({"event": "started", "STU_ID": os.getenv("STU_ID"),
                          "STU_VARIANT": os.getenv("STU_VARIANT"),
                          "ALERT_THRESHOLD_C": THRESHOLD,
                          "version": VERSION}), flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            print('{"event":"shutdown_started"}', flush=True)
    print('{"event":"shutdown_complete"}', flush=True)
