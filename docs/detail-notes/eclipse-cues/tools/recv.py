"""The loudness logger's receiver: appends each POST's body to <out_dir>/<file name in the URL path>.

Run on this machine before the relay starts (docs/ops/adding-music.md, "Log it"):
    python3 -I docs/detail-notes/eclipse-cues/tools/recv.py <out_dir> [port]
Input: POSTs from log_relay.server.luau (one per batch of rows, one at a time, the URL path being "<key>.csv"). Output: one CSV per
track in out_dir, the bodies appended as they come, whatever their columns (log_tracks.client.luau's header row comes
first; use an empty scratch folder: a rerun appends). The port defaults to PORT; pass another if it is
taken, and the same one to the relay.
"""
import http.server
import os
import sys

PORT = 8791
OUT = sys.argv[1]
port = int(sys.argv[2]) if len(sys.argv) > 2 else PORT


class Handler(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        name = os.path.basename(self.path.strip("/")) or "unnamed"
        with open(os.path.join(OUT, name), "ab") as f:
            f.write(body)
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"ok")

    def log_message(self, *args):
        pass


class Server(http.server.ThreadingHTTPServer):
    # headroom over the default listen backlog (5); the relay posts one batch at a time
    request_queue_size = 64


Server(("127.0.0.1", port), Handler).serve_forever()
