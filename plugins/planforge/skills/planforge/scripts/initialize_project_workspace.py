#!/usr/bin/env python3
"""Initialize the local, project-scoped PlanForge control-plane workspace."""

from __future__ import annotations

import argparse
import json
import sqlite3
import re
from datetime import datetime, timezone
from pathlib import Path


SCHEMA = """
CREATE TABLE IF NOT EXISTS projects (
  plan_id TEXT PRIMARY KEY,
  project_id TEXT,
  workspace_id TEXT,
  plan_version INTEGER NOT NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS evidence_snapshots (
  id TEXT PRIMARY KEY,
  plan_id TEXT NOT NULL REFERENCES projects(plan_id),
  plan_version INTEGER NOT NULL,
  source TEXT NOT NULL,
  retrieved_at TEXT NOT NULL,
  content_hash TEXT NOT NULL,
  payload_path TEXT,
  freshness_state TEXT NOT NULL DEFAULT 'unknown',
  created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS deviations (
  id TEXT NOT NULL,
  plan_id TEXT NOT NULL REFERENCES projects(plan_id),
  finding_set TEXT NOT NULL,
  severity TEXT NOT NULL,
  status TEXT NOT NULL,
  owner TEXT,
  summary TEXT NOT NULL,
  current_evidence_snapshot_id TEXT,
  updated_at TEXT NOT NULL,
  PRIMARY KEY (plan_id, finding_set, id)
);
CREATE TABLE IF NOT EXISTS deviation_events (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  plan_id TEXT NOT NULL REFERENCES projects(plan_id),
  finding_set TEXT NOT NULL,
  deviation_id TEXT NOT NULL,
  from_status TEXT,
  to_status TEXT NOT NULL,
  actor_type TEXT NOT NULL,
  actor_id TEXT NOT NULL,
  reason TEXT NOT NULL,
  changed_at TEXT NOT NULL,
  evidence_refs_json TEXT NOT NULL DEFAULT '[]'
);
CREATE TABLE IF NOT EXISTS approval_requests (
  id TEXT PRIMARY KEY,
  plan_id TEXT NOT NULL REFERENCES projects(plan_id),
  action_type TEXT NOT NULL,
  target_json TEXT NOT NULL,
  proposal_json TEXT NOT NULL,
  evidence_snapshot_ids_json TEXT NOT NULL DEFAULT '[]',
  status TEXT NOT NULL,
  requested_by TEXT NOT NULL,
  requested_at TEXT NOT NULL,
  expires_at TEXT,
  decided_at TEXT,
  decided_by TEXT
);
CREATE TABLE IF NOT EXISTS sync_runs (
  id TEXT PRIMARY KEY,
  plan_id TEXT NOT NULL REFERENCES projects(plan_id),
  source TEXT NOT NULL,
  started_at TEXT NOT NULL,
  finished_at TEXT,
  status TEXT NOT NULL,
  error TEXT
);
CREATE TABLE IF NOT EXISTS audit_events (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  plan_id TEXT NOT NULL REFERENCES projects(plan_id),
  event_type TEXT NOT NULL,
  actor_type TEXT NOT NULL,
  actor_id TEXT NOT NULL,
  occurred_at TEXT NOT NULL,
  payload_json TEXT NOT NULL DEFAULT '{}'
);
CREATE INDEX IF NOT EXISTS idx_evidence_plan ON evidence_snapshots(plan_id, retrieved_at);
CREATE INDEX IF NOT EXISTS idx_deviation_events_finding ON deviation_events(plan_id, finding_set, deviation_id, changed_at);
CREATE INDEX IF NOT EXISTS idx_approval_plan_status ON approval_requests(plan_id, status);
CREATE INDEX IF NOT EXISTS idx_sync_plan_source ON sync_runs(plan_id, source, started_at);
"""

SAFE_PLAN_ID = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]*$")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Initialize a project-scoped PlanForge control-plane workspace.")
    parser.add_argument("--workspace-root", required=True)
    parser.add_argument("--plan-id", required=True)
    parser.add_argument("--plan-version", required=True, type=int)
    parser.add_argument("--project-id")
    parser.add_argument("--workspace-id")
    parser.add_argument("--display-name")
    parser.add_argument("--plan-dir")
    return parser.parse_args()


def workspace_path(root: Path, value: str) -> Path:
    candidate = Path(value).expanduser().resolve()
    if candidate != root and root not in candidate.parents:
        raise SystemExit("plan-dir must be inside --workspace-root")
    return candidate


def main() -> None:
    args = parse_args()
    root = Path(args.workspace_root).expanduser().resolve()
    if not SAFE_PLAN_ID.fullmatch(args.plan_id):
        raise SystemExit("plan-id must contain only letters, numbers, dots, underscores, and hyphens")
    projects_root = (root / ".planforge" / "projects").resolve()
    project_dir = (projects_root / args.plan_id).resolve()
    if projects_root != project_dir.parent:
        raise SystemExit("plan-id resolves outside the workspace project directory")
    plan_directory = workspace_path(root, args.plan_dir) if args.plan_dir else None
    state_dir = project_dir / "state"
    state_dir.mkdir(parents=True, exist_ok=True)
    gitignore = root / ".planforge" / ".gitignore"
    gitignore.parent.mkdir(parents=True, exist_ok=True)
    existing_gitignore = gitignore.read_text(encoding="utf-8") if gitignore.exists() else ""
    required_gitignore = "workspace.sqlite3\nworkspace.sqlite3-wal\nworkspace.sqlite3-shm\nprojects/*/state/*.sqlite3\nprojects/*/state/*.sqlite3-wal\nprojects/*/state/*.sqlite3-shm\n"
    missing_gitignore = [line for line in required_gitignore.splitlines() if line not in existing_gitignore.splitlines()]
    if missing_gitignore:
        suffix = "" if not existing_gitignore or existing_gitignore.endswith("\n") else "\n"
        gitignore.write_text(existing_gitignore + suffix + "\n".join(missing_gitignore) + "\n", encoding="utf-8")

    now = datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    database = state_dir / "planforge.sqlite3"
    with sqlite3.connect(database) as connection:
        connection.executescript(SCHEMA)
        existing = connection.execute("SELECT plan_version, project_id, workspace_id, created_at FROM projects WHERE plan_id = ?", (args.plan_id,)).fetchone()
        if existing and existing[0] != args.plan_version:
            raise SystemExit(f"existing project has planVersion {existing[0]}, requested {args.plan_version}")
        connection.execute(
            "INSERT INTO projects(plan_id, project_id, workspace_id, plan_version, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?) "
            "ON CONFLICT(plan_id) DO UPDATE SET project_id=excluded.project_id, workspace_id=excluded.workspace_id, plan_version=excluded.plan_version, updated_at=excluded.updated_at",
            (args.plan_id, args.project_id, args.workspace_id, args.plan_version, existing[3] if existing else now, now),
        )
        connection.commit()

    metadata = {
        "planId": args.plan_id,
        "planVersion": args.plan_version,
        "projectId": args.project_id,
        "workspaceId": args.workspace_id,
        "displayName": args.display_name or args.plan_id,
        "planDir": str(plan_directory) if plan_directory else None,
    }
    (project_dir / "project.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")

    print(json.dumps({"status": "initialized", "planId": args.plan_id, "planVersion": args.plan_version, "workspace": str(project_dir), "database": str(database), "metadata": str(project_dir / "project.json")}))


if __name__ == "__main__":
    main()
