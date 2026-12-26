#!/usr/bin/env python3
"""Serve an existing Godot web export locally with WebAssembly/thread headers."""
from argparse import ArgumentParser
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


class GodotHandler(SimpleHTTPRequestHandler):
    extensions_map = {
        **SimpleHTTPRequestHandler.extensions_map,
        ".wasm": "application/wasm",
        ".pck": "application/octet-stream",
    }

    def end_headers(self):
        # Godot 4.2's threaded web export needs SharedArrayBuffer to run.
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        super().end_headers()


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument(
        "--directory", type=Path,
        default=Path(__file__).resolve().parent.parent / "exports" / "web",
    )
    parser.add_argument("--port", type=int, default=8060)
    args = parser.parse_args()
    if not (args.directory / "index.html").is_file():
        parser.error("Export Godot's Web preset first (expected index.html).")

    handler = partial(GodotHandler, directory=str(args.directory.resolve()))
    # This is a local development server, not a production hosting service.
    with ThreadingHTTPServer(("127.0.0.1", args.port), handler) as server:
        print(f"Campus explorer: http://127.0.0.1:{args.port}", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
