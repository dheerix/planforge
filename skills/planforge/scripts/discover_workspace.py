#!/usr/bin/env python3
"""Discover project-scoped PlanForge workspaces into a local registry."""

from __future__ import annotations

import argparse
import json
import sqlite3
from datetime import datetime, timezone
from pathlib import Path


REGISTRY_SCHEMA = """
CREATE TABLE IF NOT EXISTS workspace_projects (
  plan_id TEXT PRIMARY KEY,
  plan_version INTEGER NOT NULL,
  project_id TEXT,
  workspace_id TEXT,
  display_name TEXT NOT NULL,
  project_path TEXT NOT NULL,
  state_database TEXT NOT NULL,
  plan_directory TEXT,
  health TEXT,
  blockers INTEGER NOT NULL DEFAULT 0,
  deviations INTEGER NOT NULL DEFAULT 0,
  last_synced TEXT,
  discovery_state TEXT NOT NULL,
  discovery_error TEXT,
  discovered_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
"""


def now() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def read_snapshot(plan_directory: Path | None, project_path: Path | None = None) -> dict:
    snapshot = (plan_directory / "project-widget-input.json") if plan_directory else None
    if not snapshot or not snapshot.is_file():
        snapshot = (project_path / "project-widget-input.json") if project_path else None
    if not snapshot:
        return {}
    if not snapshot.is_file():
        return {}
    payload = json.loads(snapshot.read_text(encoding="utf-8"))
    return payload if isinstance(payload, dict) else {}


def discover_project(project_path: Path, workspace_root: Path) -> tuple[dict | None, str | None]:
    metadata_path = project_path / "project.json"
    database = project_path / "state" / "planforge.sqlite3"
    if not database.is_file():
        return None, "missing project state database"
    try:
        metadata = json.loads(metadata_path.read_text(encoding="utf-8")) if metadata_path.is_file() else {}
        with sqlite3.connect(database) as connection:
            row = connection.execute(
                "SELECT plan_id, project_id, workspace_id, plan_version, updated_at FROM projects ORDER BY plan_id LIMIT 1"
            ).fetchone()
        if not row:
            return None, "project state database has no project identity"
        plan_id, project_id, workspace_id, plan_version, updated_at = row
        if metadata.get("planId") and metadata["planId"] != plan_id:
            return None, "project metadata planId does not match SQLite state"
        if metadata.get("planVersion") is not None and int(metadata["planVersion"]) != plan_version:
            return None, "project metadata planVersion does not match SQLite state"
        plan_directory = Path(metadata["planDir"]).expanduser().resolve() if metadata.get("planDir") else None
        if plan_directory and plan_directory != workspace_root and workspace_root not in plan_directory.parents:
            return None, "project metadata planDir is outside the workspace root"
        snapshot = read_snapshot(plan_directory, project_path)
        if not plan_directory and (project_path / "project-widget-input.json").is_file():
            plan_directory = project_path
        project = snapshot.get("project") if isinstance(snapshot.get("project"), dict) else {}
        summary = snapshot.get("summary") if isinstance(snapshot.get("summary"), dict) else {}
        display_name = metadata.get("displayName") or project.get("name") or plan_id
        blockers = int(summary.get("blockers", 0) or 0)
        deviations = len(snapshot.get("deviations", [])) if isinstance(snapshot.get("deviations"), list) else 0
        return {
            "planId": plan_id,
            "planVersion": plan_version,
            "projectId": metadata.get("projectId") or project_id or project.get("id"),
            "workspaceId": metadata.get("workspaceId") or workspace_id or project.get("workspaceId"),
            "displayName": display_name,
            "projectPath": str(project_path),
            "stateDatabase": str(database),
            "planDirectory": str(plan_directory) if plan_directory else None,
            "health": project.get("health"),
            "blockers": blockers,
            "deviations": deviations,
            "lastSynced": project.get("lastSynced"),
            "discoveryState": "ready" if snapshot else "state_only",
            "updatedAt": updated_at,
        }, None
    except (OSError, ValueError, json.JSONDecodeError, sqlite3.Error) as error:
        return None, str(error)


def invalid_project(project_path: Path, known: tuple | None, error: str) -> dict:
    if known:
        return {
            "planId": known[0], "planVersion": known[1], "projectId": known[2], "workspaceId": known[3],
            "displayName": known[4], "projectPath": str(project_path), "stateDatabase": known[6],
            "planDirectory": known[7], "health": known[8], "blockers": known[9], "deviations": known[10],
            "lastSynced": known[11], "discoveryState": "invalid", "discoveryError": error, "updatedAt": known[14],
        }
    return {
        "planId": project_path.name, "planVersion": 0, "projectId": None, "workspaceId": None,
        "displayName": project_path.name, "projectPath": str(project_path),
        "stateDatabase": str(project_path / "state" / "planforge.sqlite3"), "planDirectory": None,
        "health": None, "blockers": 0, "deviations": 0, "lastSynced": None,
        "discoveryState": "invalid", "discoveryError": error, "updatedAt": None,
    }


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Discover project-scoped PlanForge workspaces.")
    parser.add_argument("--workspace-root", required=True)
    parser.add_argument("--output", help="Optional JSON output path; stdout is always emitted.")
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    root = Path(args.workspace_root).expanduser().resolve()
    control_root = root / ".planforge"
    projects_root = control_root / "projects"
    registry = control_root / "workspace.sqlite3"
    control_root.mkdir(parents=True, exist_ok=True)
    discovered_at = now()
    projects: list[dict] = []
    errors: list[dict] = []

    with sqlite3.connect(registry) as connection:
        connection.executescript(REGISTRY_SCHEMA)
        known_projects = {
            row[0]: row
            for row in connection.execute(
                "SELECT plan_id, plan_version, project_id, workspace_id, display_name, project_path, state_database, plan_directory, health, blockers, deviations, last_synced, discovery_state, discovery_error, updated_at FROM workspace_projects"
            )
        }
        if projects_root.is_dir():
            for project_path in sorted(path for path in projects_root.iterdir() if path.is_dir()):
                project, error = discover_project(project_path, root)
                if error:
                    errors.append({"path": str(project_path), "error": error})
                    projects.append(invalid_project(project_path, known_projects.get(project_path.name), error))
                    continue
                projects.append(project)
        for project in projects:
            if project["discoveryState"] == "invalid":
                connection.execute(
                    "INSERT INTO workspace_projects(plan_id, plan_version, project_id, workspace_id, display_name, project_path, state_database, plan_directory, health, blockers, deviations, last_synced, discovery_state, discovery_error, discovered_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) "
                    "ON CONFLICT(plan_id) DO UPDATE SET plan_version=excluded.plan_version, project_id=excluded.project_id, workspace_id=excluded.workspace_id, display_name=excluded.display_name, project_path=excluded.project_path, state_database=excluded.state_database, plan_directory=excluded.plan_directory, health=excluded.health, blockers=excluded.blockers, deviations=excluded.deviations, last_synced=excluded.last_synced, discovery_state=excluded.discovery_state, discovery_error=excluded.discovery_error, discovered_at=excluded.discovered_at, updated_at=excluded.updated_at",
                    (project["planId"], project["planVersion"], project["projectId"], project["workspaceId"], project["displayName"], project["projectPath"], project["stateDatabase"], project["planDirectory"], project["health"], project["blockers"], project["deviations"], project["lastSynced"], project["discoveryState"], project["discoveryError"], discovered_at, discovered_at),
                )
                continue
            connection.execute(
                "INSERT INTO workspace_projects(plan_id, plan_version, project_id, workspace_id, display_name, project_path, state_database, plan_directory, health, blockers, deviations, last_synced, discovery_state, discovery_error, discovered_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, ?) "
                "ON CONFLICT(plan_id) DO UPDATE SET plan_version=excluded.plan_version, project_id=excluded.project_id, workspace_id=excluded.workspace_id, display_name=excluded.display_name, project_path=excluded.project_path, state_database=excluded.state_database, plan_directory=excluded.plan_directory, health=excluded.health, blockers=excluded.blockers, deviations=excluded.deviations, last_synced=excluded.last_synced, discovery_state=excluded.discovery_state, discovery_error=excluded.discovery_error, discovered_at=excluded.discovered_at, updated_at=excluded.updated_at",
                (project["planId"], project["planVersion"], project["projectId"], project["workspaceId"], project["displayName"], project["projectPath"], project["stateDatabase"], project["planDirectory"], project["health"], project["blockers"], project["deviations"], project["lastSynced"], project["discoveryState"], discovered_at, discovered_at),
            )
        discovered_ids = {project["planId"] for project in projects}
        for plan_id, row in known_projects.items():
            if plan_id in discovered_ids:
                continue
            connection.execute(
                "UPDATE workspace_projects SET discovery_state = 'missing', discovery_error = ?, discovered_at = ?, updated_at = ? WHERE plan_id = ?",
                ("project directory is missing", discovered_at, discovered_at, plan_id),
            )
            projects.append(
                {
                    "planId": row[0],
                    "planVersion": row[1],
                    "projectId": row[2],
                    "workspaceId": row[3],
                    "displayName": row[4],
                    "projectPath": row[5],
                    "stateDatabase": row[6],
                    "planDirectory": row[7],
                    "health": row[8],
                    "blockers": row[9],
                    "deviations": row[10],
                    "lastSynced": row[11],
                    "discoveryState": "missing",
                    "discoveryError": "project directory is missing",
                    "updatedAt": row[14],
                }
            )
        connection.commit()

    result = {
        "schemaVersion": "1.0",
        "workspaceRoot": str(root),
        "registry": str(registry),
        "projects": projects,
        "errors": errors,
        "discoveredAt": discovered_at,
    }
    rendered = json.dumps(result, indent=2) + "\n"
    if args.output:
        Path(args.output).expanduser().resolve().write_text(rendered, encoding="utf-8")
    print(rendered, end="")


if __name__ == "__main__":
    main()
