#!/usr/bin/env python3
"""Serve a read-only local PlanForge API and static output package."""

from __future__ import annotations

import argparse
import json
import sqlite3
import uuid
from datetime import datetime, timezone
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse


def datetime_now() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def load_package(plan_dir: Path, project_id: str | None = None, workspace_id: str | None = None) -> dict:
    snapshot_path = plan_dir / "project-widget-input.json"
    if not snapshot_path.is_file():
        raise ValueError(f"project snapshot not found: {snapshot_path}")
    snapshot = json.loads(snapshot_path.read_text(encoding="utf-8"))
    if not isinstance(snapshot, dict):
        raise ValueError("project snapshot root must be an object")

    analyses = []
    for analysis_path in sorted(plan_dir.glob("deviations/*/deviation-analysis.json")):
        analysis = json.loads(analysis_path.read_text(encoding="utf-8"))
        if not isinstance(analysis, dict):
            continue
        analyses.append(
            {
                "findingSet": analysis_path.parent.name,
                "path": str(analysis_path.relative_to(plan_dir)),
                "analysis": analysis,
            }
        )

    project = snapshot.get("project") if isinstance(snapshot.get("project"), dict) else {}
    actual_project_id = project.get("id") or project.get("featureId")
    if project_id and project_id not in {actual_project_id, project.get("featureId")}:
        raise ValueError("project is outside the requested project scope")
    actual_workspace_id = project.get("workspaceId")
    if workspace_id and actual_workspace_id != workspace_id:
        raise ValueError("project is outside the requested workspace scope")
    deviations = []
    warnings = []
    for entry in analyses:
        analysis = entry["analysis"]
        for deviation in analysis.get("deviations", []):
            item = dict(deviation)
            item["findingSet"] = entry["findingSet"]
            deviations.append(item)
        warnings.extend(analysis.get("warnings", []))

    return {
        "schemaVersion": "1.0",
        "project": project,
        "summary": snapshot.get("summary", {}),
        "phases": snapshot.get("phases", []),
        "repositories": snapshot.get("repositories", []),
        "deviations": deviations,
        "warnings": sorted(set(warnings)),
        "sources": {
            "projectSnapshot": str(snapshot_path.relative_to(plan_dir)),
            "deviationAnalyses": [entry["path"] for entry in analyses],
        },
        "scope": {
            "projectId": actual_project_id,
            "workspaceId": actual_workspace_id,
        },
    }


def status_model() -> dict:
    return json.loads((Path(__file__).resolve().parents[1] / "references" / "deviation-status-model.json").read_text(encoding="utf-8"))


def state_database(plan_dir: Path) -> Path | None:
    path = plan_dir / "state" / "planforge.sqlite3"
    return path if path.is_file() else None


def overlay_state(package: dict, database: Path | None) -> dict:
    if not database:
        return package
    model = status_model()
    with sqlite3.connect(database) as connection:
        for item in package["deviations"]:
            item["allowedTransitions"] = model.get("transitions", {}).get(item.get("status"), [])
            row = connection.execute("SELECT status, updated_at FROM deviations WHERE plan_id = ? AND finding_set = ? AND id = ?", (package["project"].get("featureId"), item.get("findingSet"), item.get("id"))).fetchone()
            if not row:
                continue
            item["status"] = row[0]
            item["statusUpdatedAt"] = row[1]
            item["stateSource"] = "sqlite"
            item["allowedTransitions"] = model.get("transitions", {}).get(row[0], [])
            item["statusHistory"] = [
                {"fromStatus": event[0], "toStatus": event[1], "actorType": event[2], "actorId": event[3], "reason": event[4], "changedAt": event[5], "evidenceRefs": json.loads(event[6])}
                for event in connection.execute("SELECT from_status, to_status, actor_type, actor_id, reason, changed_at, evidence_refs_json FROM deviation_events WHERE plan_id = ? AND finding_set = ? AND deviation_id = ? ORDER BY changed_at", (package["project"].get("featureId"), item.get("findingSet"), item.get("id")))
            ]
    return package


def status_payload(package: dict) -> dict:
    project = package["project"]
    deviations = package["deviations"]
    blockers = sum(1 for item in deviations if item.get("severity") == "blocker")
    active = sum(1 for item in deviations if item.get("status") not in {"resolved", "dismissed"})
    return {
        "schemaVersion": "1.0",
        "status": "ok",
        "plan": {
            "planId": project.get("featureId") or project.get("id"),
            "planVersion": project.get("planVersion"),
        },
        "health": project.get("health"),
        "lastSynced": project.get("lastSynced"),
        "repositories": len(package["repositories"]),
        "deviations": len(deviations),
        "activeDeviations": active,
        "blockers": blockers,
        "warnings": len(package["warnings"]),
        "sources": package["sources"],
        "sync": {
            "state": "degraded" if package["warnings"] else "ok",
            "lastSynced": project.get("lastSynced"),
            "errors": package["warnings"],
        },
    }


def api_payload(plan_dir: Path, path: str, query: dict[str, list[str]], database: Path | None = None) -> dict:
    package = overlay_state(load_package(plan_dir), database)
    if path == "/api/status":
        return status_payload(package)
    if path == "/api/project":
        return package
    if path == "/api/deviations":
        deviations = package["deviations"]
        for key in ("status", "severity", "owner", "findingSet"):
            if query.get(key):
                values = set(query[key])
                deviations = [item for item in deviations if item.get(key) in values]
        return {"schemaVersion": "1.0", "deviations": deviations, "warnings": package["warnings"]}
    if path == "/api/repositories":
        return {"schemaVersion": "1.0", "repositories": package["repositories"]}
    if path.startswith("/api/repositories/"):
        repository_id = path.removeprefix("/api/repositories/")
        for repository in package["repositories"]:
            if repository.get("id") == repository_id:
                return {"schemaVersion": "1.0", "repository": repository}
        raise KeyError(repository_id)
    if path.startswith("/api/deviations/"):
        finding_set, deviation_id = path.removeprefix("/api/deviations/").split("/", 1)
        for deviation in package["deviations"]:
            if deviation.get("findingSet") == finding_set and deviation.get("id") == deviation_id:
                return {"schemaVersion": "1.0", "deviation": deviation}
        raise KeyError(f"{finding_set}/{deviation_id}")
    raise KeyError(path)


class PlanForgeHandler(SimpleHTTPRequestHandler):
    plan_dir: Path
    auth_token: str | None
    project_id: str | None
    workspace_id: str | None
    database: Path | None

    def send_json(self, payload: dict, status: int = 200) -> None:
        body = json.dumps(payload, ensure_ascii=False, indent=2).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def read_json(self) -> dict:
        length = int(self.headers.get("Content-Length", "0"))
        payload = json.loads(self.rfile.read(length) or b"{}")
        if not isinstance(payload, dict):
            raise ValueError("request body must be a JSON object")
        return payload

    def do_POST(self) -> None:  # noqa: N802
        parsed = urlparse(self.path)
        path = parsed.path
        if not path.startswith("/api/"):
            self.send_error(404, "PlanForge resource not found")
            return
        if self.auth_token and self.headers.get("Authorization", "") != f"Bearer {self.auth_token}":
            self.send_error(401, "PlanForge API authorization required")
            return
        if not self.database:
            self.send_error(409, "PlanForge control-plane state is not initialized")
            return
        try:
            payload = self.read_json()
            package = overlay_state(load_package(self.plan_dir, self.project_id, self.workspace_id), self.database)
            if path.startswith("/api/deviations/") and path.endswith("/propose-status"):
                finding_set, deviation_id, _ = path.removeprefix("/api/deviations/").split("/", 2)
                deviation = next((item for item in package["deviations"] if item.get("findingSet") == finding_set and item.get("id") == deviation_id), None)
                if not deviation:
                    raise KeyError(deviation_id)
                to_status = payload.get("toStatus")
                if to_status not in deviation.get("allowedTransitions", status_model().get("transitions", {}).get(deviation.get("status"), [])):
                    raise ValueError(f"invalid transition to {to_status}")
                if not isinstance(payload.get("reason"), str) or not payload["reason"].strip():
                    raise ValueError("reason is required")
                approval_id = f"approval-{uuid.uuid4().hex}"
                plan_id = package["project"].get("featureId")
                now = datetime_now()
                with sqlite3.connect(self.database) as connection:
                    connection.execute("INSERT OR IGNORE INTO deviations(id, plan_id, finding_set, severity, status, owner, summary, current_evidence_snapshot_id, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)", (deviation_id, plan_id, finding_set, deviation.get("severity", deviation.get("kind", "medium")), deviation.get("status", "detected"), deviation.get("owner"), deviation.get("summary", deviation.get("title", "Deviation")), None, now))
                    connection.execute("INSERT INTO approval_requests(id, plan_id, action_type, target_json, proposal_json, evidence_snapshot_ids_json, status, requested_by, requested_at, expires_at, decided_at, decided_by) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)", (approval_id, plan_id, "deviation_status", json.dumps({"findingSet": finding_set, "deviationId": deviation_id}), json.dumps({"toStatus": to_status, "reason": payload["reason"]}), "[]", "proposed", payload.get("actorId", "tech-lead"), now, None, None, None))
                    connection.execute("INSERT INTO audit_events(plan_id, event_type, actor_type, actor_id, occurred_at, payload_json) VALUES (?, ?, ?, ?, ?, ?)", (plan_id, "approval_proposed", "user", payload.get("actorId", "tech-lead"), now, json.dumps({"approvalId": approval_id, "findingSet": finding_set, "deviationId": deviation_id, "toStatus": to_status})))
                self.send_json({"status": "proposed", "approvalId": approval_id, "findingSet": finding_set, "deviationId": deviation_id, "toStatus": to_status}, 201)
                return
            if path.startswith("/api/approvals/") and path.endswith("/transition"):
                approval_id = path.removeprefix("/api/approvals/").removesuffix("/transition")
                action = payload.get("action")
                plan_id = package["project"].get("featureId")
                with sqlite3.connect(self.database) as connection:
                    approval = connection.execute("SELECT status, target_json, proposal_json FROM approval_requests WHERE id = ? AND plan_id = ?", (approval_id, plan_id)).fetchone()
                    if not approval:
                        raise KeyError(approval_id)
                    if approval[0] != "proposed" or action not in {"approve", "reject"}:
                        raise ValueError("approval must be proposed and action must be approve or reject")
                    now = datetime_now()
                    actor_id = payload.get("actorId", "tech-lead")
                    if action == "reject":
                        connection.execute("UPDATE approval_requests SET status='rejected', decided_at=?, decided_by=? WHERE id=?", (now, actor_id, approval_id))
                        connection.execute("INSERT INTO audit_events(plan_id, event_type, actor_type, actor_id, occurred_at, payload_json) VALUES (?, ?, ?, ?, ?, ?)", (plan_id, "approval_rejected", "user", actor_id, now, json.dumps({"approvalId": approval_id, "reason": payload.get("reason", "Rejected by reviewer")})))
                        self.send_json({"status": "rejected", "approvalId": approval_id})
                        return
                    target = json.loads(approval[1]); proposal = json.loads(approval[2]); finding_set = target["findingSet"]; deviation_id = target["deviationId"]
                    current = connection.execute("SELECT status FROM deviations WHERE plan_id=? AND finding_set=? AND id=?", (plan_id, finding_set, deviation_id)).fetchone()
                    if not current or proposal["toStatus"] not in status_model().get("transitions", {}).get(current[0], []):
                        raise ValueError("approval target is no longer a valid transition")
                    connection.execute("UPDATE approval_requests SET status='approved', decided_at=?, decided_by=? WHERE id=?", (now, actor_id, approval_id))
                    connection.execute("INSERT INTO deviation_events(plan_id, finding_set, deviation_id, from_status, to_status, actor_type, actor_id, reason, changed_at, evidence_refs_json) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)", (plan_id, finding_set, deviation_id, current[0], proposal["toStatus"], "user", actor_id, proposal["reason"], now, "[]"))
                    connection.execute("UPDATE deviations SET status=?, updated_at=? WHERE plan_id=? AND finding_set=? AND id=?", (proposal["toStatus"], now, plan_id, finding_set, deviation_id))
                    connection.execute("UPDATE approval_requests SET status='executed' WHERE id=?", (approval_id,))
                    connection.execute("INSERT INTO audit_events(plan_id, event_type, actor_type, actor_id, occurred_at, payload_json) VALUES (?, ?, ?, ?, ?, ?)", (plan_id, "approval_executed", "user", actor_id, now, json.dumps({"approvalId": approval_id, "findingSet": finding_set, "deviationId": deviation_id, "externalWrite": False})))
                self.send_json({"status": "executed", "approvalId": approval_id, "deviationId": deviation_id, "newStatus": proposal["toStatus"]})
                return
            self.send_error(404, "PlanForge resource not found")
        except (KeyError, ValueError, json.JSONDecodeError) as error:
            self.send_error(400, str(error))


    def do_GET(self) -> None:  # noqa: N802
        parsed = urlparse(self.path)
        path = parsed.path
        if path.startswith("/api/") and self.auth_token:
            authorization = self.headers.get("Authorization", "")
            if authorization != f"Bearer {self.auth_token}":
                self.send_error(401, "PlanForge API authorization required")
                return
        if path == "/api/health":
            self.send_json({"status": "ok", "service": "planforge"})
            return
        if path.startswith("/api/"):
            try:
                package = overlay_state(load_package(self.plan_dir, self.project_id, self.workspace_id), self.database)
                if path == "/api/status":
                    self.send_json(status_payload(package))
                elif path == "/api/project":
                    self.send_json(package)
                elif path == "/api/deviations":
                    deviations = package["deviations"]
                    query = parse_qs(parsed.query)
                    for key in ("status", "severity", "owner", "findingSet"):
                        if query.get(key):
                            values = set(query[key])
                            deviations = [item for item in deviations if item.get(key) in values]
                    self.send_json({"schemaVersion": "1.0", "deviations": deviations, "warnings": package["warnings"]})
                else:
                    self.send_json(api_payload(self.plan_dir, path, parse_qs(parsed.query), self.database))
            except (KeyError, ValueError):
                self.send_error(404, "PlanForge resource not found")
            return
        super().do_GET()

    def log_message(self, format: str, *args: object) -> None:
        return


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Serve a PlanForge package and project-scoped control-plane API.")
    parser.add_argument("--plan-dir", required=True, help="PlanForge output directory.")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8080)
    parser.add_argument("--auth-token", default=None, help="Bearer token required for API requests.")
    parser.add_argument("--project-id", default=None, help="Restrict API data to this project id or feature id.")
    parser.add_argument("--workspace-id", default=None, help="Restrict API data to this workspace id.")
    parser.add_argument("--state-db", default=None, help="SQLite control-plane database; defaults to <plan-dir>/state/planforge.sqlite3 when present.")
    parser.add_argument("--check", action="store_true", help="Validate and print the dynamic status payload without serving.")
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    plan_dir = Path(args.plan_dir).expanduser().resolve()
    if not plan_dir.is_dir():
        raise SystemExit(f"PlanForge output directory not found: {plan_dir}")
    package = load_package(plan_dir, args.project_id, args.workspace_id)
    database = Path(args.state_db).expanduser().resolve() if args.state_db else state_database(plan_dir)
    if args.check:
        status = status_payload(package)
        status["endpointChecks"] = {
            "project": bool(api_payload(plan_dir, "/api/project", {})),
            "deviations": len(api_payload(plan_dir, "/api/deviations", {})["deviations"]),
            "repositories": len(api_payload(plan_dir, "/api/repositories", {})["repositories"]),
            "filteredBlockers": len(api_payload(plan_dir, "/api/deviations", {"severity": ["blocker"]})["deviations"]),
        }
        print(json.dumps(status, indent=2))
        return

    handler = type(
        "BoundPlanForgeHandler",
        (PlanForgeHandler,),
        {
            "plan_dir": plan_dir,
            "auth_token": args.auth_token,
            "project_id": args.project_id,
            "workspace_id": args.workspace_id,
            "database": database,
        },
    )
    def handler_init(self, *handler_args, **handler_kwargs):
        PlanForgeHandler.__init__(self, *handler_args, directory=str(plan_dir), **handler_kwargs)

    handler.__init__ = handler_init
    server = ThreadingHTTPServer((args.host, args.port), handler)
    print(f"http://{args.host}:{server.server_port}", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
