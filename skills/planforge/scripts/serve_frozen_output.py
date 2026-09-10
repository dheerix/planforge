#!/usr/bin/env python3
"""Serve a generated PlanForge frozen-output HTML file over localhost."""

from __future__ import annotations

import argparse
import os
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import quote


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Serve a generated PlanForge frozen-output HTML file over localhost."
    )
    parser.add_argument("--file", required=True, help="Path to the generated HTML file.")
    parser.add_argument(
        "--host",
        default="127.0.0.1",
        help="Host interface to bind. Defaults to 127.0.0.1.",
    )
    parser.add_argument(
        "--port",
        type=int,
        default=0,
        help="Port to bind. Defaults to 0 for an ephemeral port.",
    )
    parser.add_argument(
        "--root",
        default=None,
        help="Optional root directory to serve. Defaults to the HTML file's parent directory.",
    )
    return parser.parse_args()


class QuietHandler(SimpleHTTPRequestHandler):
    """Simple static handler with quieter logs and no-cache headers."""

    def log_message(self, fmt: str, *args: object) -> None:  # noqa: A003
        return

    def end_headers(self) -> None:
        self.send_header("Cache-Control", "no-store, max-age=0")
        self.send_header("Pragma", "no-cache")
        self.send_header("Expires", "0")
        super().end_headers()


def main() -> None:
    args = parse_args()
    file_path = Path(args.file).expanduser().resolve()
    if not file_path.is_file():
        raise SystemExit(f"HTML file not found: {file_path}")

    root = Path(args.root).expanduser().resolve() if args.root else file_path.parent
    if not root.is_dir():
        raise SystemExit(f"Serve root is not a directory: {root}")

    try:
        relative_path = file_path.relative_to(root)
    except ValueError as error:
        raise SystemExit(f"HTML file must be inside serve root. file={file_path} root={root}") from error

    handler = partial(QuietHandler, directory=os.fspath(root))
    server = ThreadingHTTPServer((args.host, args.port), handler)
    relative_url = quote(relative_path.as_posix(), safe="/")
    url = f"http://{args.host}:{server.server_address[1]}/{relative_url}"
    print(url, flush=True)

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
