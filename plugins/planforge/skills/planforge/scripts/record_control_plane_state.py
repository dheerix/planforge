#!/usr/bin/env python3
"""Persist validated PlanForge control-plane state in the project SQLite store."""

from __future__ import annotations

import argparse
import json
import sqlite3
from datetime import datetime, timezone
from pathlib import Path

DEVIATION_STATUSES = {
    "detected", "acknowledged", "resolving", "resolved", "accepted_risk", "dismissed", "blocked", "stale"
}
DEVIATION_TRANSITIONS = {
    "detected": {"acknowledged", "resolving", "blocked", "dismissed", "stale"},
    "acknowledged": {"resolving", "accepted_risk", "blocked", "dismissed", "stale"},
    "resolving": {"resolved", "accepted_risk", "blocked", "stale"},
    "blocked": {"acknowledged", "resolving", "accepted_risk", "dismissed", "stale"},
    "resolved": {"stale"},
    "accepted_risk": {"stale"},
    "dismissed": {"detected"},
    "stale": {"detected"},
}
APPROVAL_STATUSES = {"proposed", "approved", "rejected", "expired", "executed", "failed"}
ACTOR_TYPES = {"human", "user", "agent", "system"}

def now() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def load_payload(value: str) -> dict:
    payload = json.loads(value)
    if not isinstance(payload, dict):
        raise SystemExit("--payload must be a JSON object")
    return payload


def require(payload: dict, *keys: str) -> None:
    missing = [key for key in keys if payload.get(key) in (None, "")]
    if missing:
        raise SystemExit(f"payload missing required fields: {', '.join(missing)}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Record PlanForge control-plane state in SQLite.")
    parser.add_argument("--database", required=True)
    parser.add_argument("--plan-id", required=True)
    parser.add_argument("--plan-version", required=True, type=int)
    parser.add_argument("--operation", required=True, choices=("evidence", "deviation", "status", "approval", "approval_transition", "sync", "audit"))
    parser.add_argument("--payload", required=True, help="Operation payload as a JSON object")
    args = parser.parse_args()
    payload = load_payload(args.payload)
    database = Path(args.database).expanduser().resolve()
    if not database.is_file():
        raise SystemExit(f"control-plane database not found: {database}")

    with sqlite3.connect(database) as connection:
        connection.execute("PRAGMA foreign_keys = ON")
        project = connection.execute("SELECT plan_version FROM projects WHERE plan_id = ?", (args.plan_id,)).fetchone()
        if not project:
            raise SystemExit(f"project not initialized: {args.plan_id}")
        if project[0] != args.plan_version:
            raise SystemExit(f"plan version mismatch: database has {project[0]}, received {args.plan_version}")

        if args.operation == "evidence":
            require(payload, "id", "source", "retrievedAt", "contentHash")
            connection.execute(
                "INSERT OR REPLACE INTO evidence_snapshots(id, plan_id, plan_version, source, retrieved_at, content_hash, payload_path, freshness_state, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
                (payload["id"], args.plan_id, args.plan_version, payload["source"], payload["retrievedAt"], payload["contentHash"], payload.get("payloadPath"), payload.get("freshnessState", "unknown"), now()),
            )
            result = {"operation": args.operation, "id": payload["id"]}
        elif args.operation == "deviation":
            require(payload, "id", "findingSet", "severity", "status", "summary")
            if payload["status"] not in DEVIATION_STATUSES:
                raise SystemExit(f"unsupported deviation status: {payload['status']}")
            connection.execute(
                "INSERT INTO deviations(id, plan_id, finding_set, severity, status, owner, summary, current_evidence_snapshot_id, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT(plan_id, finding_set, id) DO UPDATE SET severity=excluded.severity, status=excluded.status, owner=excluded.owner, summary=excluded.summary, current_evidence_snapshot_id=excluded.current_evidence_snapshot_id, updated_at=excluded.updated_at",
                (payload["id"], args.plan_id, payload["findingSet"], payload["severity"], payload["status"], payload.get("owner"), payload["summary"], payload.get("evidenceSnapshotId"), now()),
            )
            result = {"operation": args.operation, "id": payload["id"], "findingSet": payload["findingSet"]}
        elif args.operation == "status":
            require(payload, "id", "findingSet", "fromStatus", "toStatus", "actorType", "actorId", "reason", "changedAt")
            current = connection.execute("SELECT status FROM deviations WHERE plan_id = ? AND finding_set = ? AND id = ?", (args.plan_id, payload["findingSet"], payload["id"])).fetchone()
            if not current:
                raise SystemExit(f"deviation not initialized: {payload['findingSet']}/{payload['id']}")
            if current[0] != payload["fromStatus"]:
                raise SystemExit(f"status history starts at {current[0]}, not {payload['fromStatus']}")
            if payload["fromStatus"] not in DEVIATION_STATUSES or payload["toStatus"] not in DEVIATION_STATUSES:
                raise SystemExit("unsupported deviation status")
            if payload["toStatus"] not in DEVIATION_TRANSITIONS.get(payload["fromStatus"], set()):
                raise SystemExit(f"deviation transition not allowed: {payload['fromStatus']} -> {payload['toStatus']}")
            if payload["actorType"] not in ACTOR_TYPES:
                raise SystemExit(f"unsupported actor type: {payload['actorType']}")
            connection.execute(
                "INSERT INTO deviation_events(plan_id, finding_set, deviation_id, from_status, to_status, actor_type, actor_id, reason, changed_at, evidence_refs_json) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                (args.plan_id, payload["findingSet"], payload["id"], payload["fromStatus"], payload["toStatus"], payload["actorType"], payload["actorId"], payload["reason"], payload["changedAt"], json.dumps(payload.get("evidenceRefs", []))),
            )
            connection.execute("UPDATE deviations SET status = ?, updated_at = ? WHERE plan_id = ? AND finding_set = ? AND id = ?", (payload["toStatus"], now(), args.plan_id, payload["findingSet"], payload["id"]))
            result = {"operation": args.operation, "id": payload["id"], "status": payload["toStatus"]}
        elif args.operation == "approval":
            require(payload, "id", "actionType", "target", "proposal", "requestedBy", "requestedAt")
            approval_status = payload.get("status", "proposed")
            if approval_status != "proposed":
                raise SystemExit("approval requests must start in proposed status")
            connection.execute(
                "INSERT INTO approval_requests(id, plan_id, action_type, target_json, proposal_json, evidence_snapshot_ids_json, status, requested_by, requested_at, expires_at, decided_at, decided_by) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                (payload["id"], args.plan_id, payload["actionType"], json.dumps(payload["target"]), json.dumps(payload["proposal"]), json.dumps(payload.get("evidenceSnapshotIds", [])), approval_status, payload["requestedBy"], payload["requestedAt"], payload.get("expiresAt"), None, None),
            )
            result = {"operation": args.operation, "id": payload["id"], "status": approval_status}
        elif args.operation == "approval_transition":
            require(payload, "id", "toStatus", "actorType", "actorId", "reason", "decidedAt")
            if payload["toStatus"] not in APPROVAL_STATUSES:
                raise SystemExit(f"unsupported approval status: {payload['toStatus']}")
            if payload["actorType"] not in ACTOR_TYPES:
                raise SystemExit(f"unsupported actor type: {payload['actorType']}")
            if payload["toStatus"] == "approved" and payload["actorType"] not in {"human", "user"}:
                raise SystemExit("approval must be granted by a human actor")
            allowed = {
                "proposed": {"approved", "rejected", "expired"},
                "approved": {"executed", "failed", "expired"},
            }
            request = connection.execute("SELECT status FROM approval_requests WHERE id = ? AND plan_id = ?", (payload["id"], args.plan_id)).fetchone()
            if not request:
                raise SystemExit(f"approval request not initialized: {payload['id']}")
            current_status = request[0]
            if payload["toStatus"] not in allowed.get(current_status, set()):
                raise SystemExit(f"approval transition not allowed: {current_status} -> {payload['toStatus']}")
            connection.execute("UPDATE approval_requests SET status = ?, decided_at = ?, decided_by = ? WHERE id = ? AND plan_id = ?", (payload["toStatus"], payload["decidedAt"], payload["actorId"], payload["id"], args.plan_id))
            connection.execute("INSERT INTO audit_events(plan_id, event_type, actor_type, actor_id, occurred_at, payload_json) VALUES (?, ?, ?, ?, ?, ?)", (args.plan_id, "approval_" + payload["toStatus"], payload["actorType"], payload["actorId"], payload["decidedAt"], json.dumps({"approvalId": payload["id"], "fromStatus": current_status, "reason": payload["reason"], "result": payload.get("result")})))
            result = {"operation": args.operation, "id": payload["id"], "fromStatus": current_status, "status": payload["toStatus"]}
        elif args.operation == "sync":
            require(payload, "id", "source", "startedAt", "status")
            connection.execute("INSERT INTO sync_runs(id, plan_id, source, started_at, finished_at, status, error) VALUES (?, ?, ?, ?, ?, ?, ?)", (payload["id"], args.plan_id, payload["source"], payload["startedAt"], payload.get("finishedAt"), payload["status"], payload.get("error")))
            result = {"operation": args.operation, "id": payload["id"]}
        else:
            require(payload, "eventType", "actorType", "actorId", "occurredAt")
            connection.execute("INSERT INTO audit_events(plan_id, event_type, actor_type, actor_id, occurred_at, payload_json) VALUES (?, ?, ?, ?, ?, ?)", (args.plan_id, payload["eventType"], payload["actorType"], payload["actorId"], payload["occurredAt"], json.dumps(payload.get("data", {}))))
            result = {"operation": args.operation, "eventType": payload["eventType"]}
        connection.commit()
    print(json.dumps({"status": "recorded", **result}))


if __name__ == "__main__":
    main()
