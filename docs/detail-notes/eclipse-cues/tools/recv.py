"""The loudness logger's receiver: writes each POST's body to <out_dir>/<file name in the URL path>.

Run on this machine before the relay starts (docs/ops/adding-music.md, "Log it"); register_songs.py
(docs/detail-notes/show-control/tools/) runs it for the registration path:
    python3 -I docs/detail-notes/eclipse-cues/tools/recv.py <out_dir> [port] [--until NAME]
Input: POSTs from log_relay.server.luau (one per batch of rows, one at a time, the URL path being "<key>.csv", the
batch's number in the SEQ_HEADER header). Output: one file per track in out_dir, whatever its columns
(log_tracks.client.luau's header row comes first). Batch FIRST_SEQ (the header) starts the file afresh and every later
batch appends, so a track re-logged on its own replaces its earlier log. The relay posts a file's batches in order, so
its header lands first; if every try of a header fails, the later batches append to the earlier file, but that track
then has a lost batch and the logger re-logs it. The port defaults to PORT; pass another if it is taken, and the same
one to the relay. With --until NAME it exits after it has written a post to NAME (the logger's summary); without, it
runs until stopped.
"""
import argparse
import http.server
import os
import threading

PORT = 8791
SEQ_HEADER = "X-Cue-Seq"  # log_relay.server.luau's SEQ_HEADER
FIRST_SEQ = "0"  # a file's first batch, the logger's header row

parser = argparse.ArgumentParser(description="the band logger's receiver")
parser.add_argument("out_dir")
parser.add_argument("port", nargs="?", type=int, default=PORT)
parser.add_argument("--until", default=None, help="exit after a post to this file name")
args = parser.parse_args()


class Handler(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        name = os.path.basename(self.path.strip("/")) or "unnamed"
        mode = "wb" if self.headers.get(SEQ_HEADER) == FIRST_SEQ else "ab"
        with open(os.path.join(args.out_dir, name), mode) as f:
            f.write(body)
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"ok")
        if args.until is not None and name == args.until:
            # shutdown waits for serve_forever's loop, so it runs off this handler's thread
            threading.Thread(target=self.server.shutdown).start()

    def log_message(self, *args):
        pass


class Server(http.server.ThreadingHTTPServer):
    # headroom over the default listen backlog (5); the relay posts one batch at a time
    request_queue_size = 64


with Server(("127.0.0.1", args.port), Handler) as server:
    server.serve_forever()
