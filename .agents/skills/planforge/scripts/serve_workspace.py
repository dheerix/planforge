#!/usr/bin/env python3
"""Serve the PlanForge workspace launcher and project-scoped dashboard links."""

from __future__ import annotations

import argparse
import json
import mimetypes
import subprocess
import sys
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import unquote, urlparse


SCRIPT_DIR = Path(__file__).resolve().parent
ASSET = SCRIPT_DIR.parent / "assets" / "workspace-launcher.html"
ALLOWED_PROJECT_FILES = {"dashboard.html", "project-widget.html"}


def discover(workspace_root: Path) -> dict:
    command = [sys.executable, str(SCRIPT_DIR / "discover_workspace.py"), "--workspace-root", str(workspace_root)]
    result = subprocess.run(command, check=True, capture_output=True, text=True)
    payload = json.loads(result.stdout)
    for project in payload.get("projects", []):
        project["dashboardUrl"] = f"/projects/{project['planId']}/dashboard.html"
    return payload


class WorkspaceHandler(SimpleHTTPRequestHandler):
    workspace_root: Path
    auth_token: str | None
    payload: dict

    def send_json(self, payload: dict, status: int = 200) -> None:
        rendered = json.dumps(payload, indent=2).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(rendered)))
        self.end_headers()
        self.wfile.write(rendered)

    def authorized(self, path: str) -> bool:
        protected = path.startswith("/api/") or path.startswith("/projects/")
        if not self.auth_token or not protected:
            return True
        return self.headers.get("Authorization", "") == f"Bearer {self.auth_token}"

    def serve_file(self, path: Path) -> None:
        if not path.is_file():
            self.send_error(404, "PlanForge resource not found")
            return
        content = path.read_bytes()
        self.send_response(200)
        self.send_header("Content-Type", mimetypes.guess_type(str(path))[0] or "application/octet-stream")
        self.send_header("Content-Length", str(len(content)))
        self.end_headers()
        self.wfile.write(content)

    def do_GET(self) -> None:  # noqa: N802
        parsed = urlparse(self.path)
        path = parsed.path
        if not self.authorized(path):
            self.send_error(401, "PlanForge API authorization required")
            return
        if path in {"/", "/workspace.html"}:
            self.serve_file(ASSET)
            return
        if path in {"/api/workspace", "/api/projects"}:
            self.send_json(self.payload)
            return
        if path.startswith("/projects/"):
            parts = [unquote(part) for part in path.split("/") if part]
            if len(parts) != 3 or parts[2] not in ALLOWED_PROJECT_FILES:
                self.send_error(403, "Only supported top-level dashboard and widget resources are available")
                return
            plan_id = parts[1]
            project = next((item for item in self.payload.get("projects", []) if item.get("planId") == plan_id), None)
            if not project:
                self.send_error(404, "PlanForge project not found")
                return
            project_root = Path(project["projectPath"]).resolve()
            resource = (project_root.joinpath(*parts[2:])).resolve()
            if project_root != resource and project_root not in resource.parents:
                self.send_error(403, "PlanForge project path rejected")
                return
            self.serve_file(resource)
            return
        self.send_error(404, "PlanForge resource not found")

    def log_message(self, format: str, *args: object) -> None:
        return


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Serve the PlanForge workspace launcher.")
    parser.add_argument("--workspace-root", required=True)
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8082)
    parser.add_argument("--auth-token", default=None)
    parser.add_argument("--check", action="store_true", help="Discover and print the workspace payload without serving.")
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    workspace_root = Path(args.workspace_root).expanduser().resolve()
    if not workspace_root.is_dir():
        raise SystemExit(f"workspace root not found: {workspace_root}")
    payload = discover(workspace_root)
    if args.check:
        print(json.dumps(payload, indent=2))
        return
    handler = type("BoundWorkspaceHandler", (WorkspaceHandler,), {"workspace_root": workspace_root, "auth_token": args.auth_token, "payload": payload})
    server = ThreadingHTTPServer((args.host, args.port), handler)
    print(f"http://{args.host}:{server.server_port}/workspace.html", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
