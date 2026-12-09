#!/usr/bin/env python3
"""Tiny static server for the Godot web build (no caching, correct .wasm type)."""
import argparse
import functools
import http.server
import os
import sys


class Handler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {
        **http.server.SimpleHTTPRequestHandler.extensions_map,
        ".wasm": "application/wasm",
        ".pck": "application/octet-stream",
        ".js": "application/javascript",
    }

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def log_message(self, fmt, *args):
        pass


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=8060)
    ap.add_argument("--dir", default="build/web")
    args = ap.parse_args()
    if not os.path.isfile(os.path.join(args.dir, "index.html")):
        sys.exit(f"No build found in {args.dir}. Run: bash tools/web.sh")
    handler = functools.partial(Handler, directory=args.dir)
    try:
        server = http.server.ThreadingHTTPServer(("0.0.0.0", args.port), handler)
    except OSError:
        sys.exit(f"Port {args.port} is already in use (the game may already be running). "
                 f"Open the Ports tab, or stop the other server first.")
    print(f"==> Idle Acres is running at http://localhost:{args.port}")
    print("    In Codespaces: open the Ports tab and click the globe icon next to port "
          f"{args.port}. Press Ctrl+C to stop.")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nStopped.")


if __name__ == "__main__":
    main()
