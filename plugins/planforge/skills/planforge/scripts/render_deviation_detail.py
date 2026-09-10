#!/usr/bin/env python3
"""Render a generic PlanForge deviation detail page from a plan package."""

from __future__ import annotations

import argparse
import html
import json
import re
from pathlib import Path


def serialize(payload: object) -> str:
    return (json.dumps(payload, ensure_ascii=False).replace("&", "\\u0026").replace("<", "\\u003c").replace(">", "\\u003e").replace("\u2028", "\\u2028").replace("\u2029", "\\u2029"))


def main() -> None:
    parser = argparse.ArgumentParser(description="Render a generic PlanForge deviation detail page.")
    parser.add_argument("--plan-dir", required=True)
    parser.add_argument("--finding-set", required=True)
    parser.add_argument("--deviation-id", required=True)
    parser.add_argument("--output")
    args = parser.parse_args()
    plan_dir = Path(args.plan_dir).expanduser().resolve()
    snapshot = json.loads((plan_dir / "project-widget-input.json").read_text(encoding="utf-8"))
    selected = None
    for path in sorted(plan_dir.glob("deviations/*/deviation-analysis.json")):
        if path.parent.name != args.finding_set:
            continue
        analysis = json.loads(path.read_text(encoding="utf-8"))
        for item in analysis.get("deviations", []):
            if item.get("id") == args.deviation_id:
                selected = dict(item)
                selected["findingSet"] = args.finding_set
                break
    if selected is None:
        raise SystemExit(f"Deviation not found: {args.finding_set}/{args.deviation_id}")
    project = snapshot.get("project") or {}
    safe_set = re.sub(r"[^a-z0-9]+", "-", args.finding_set.lower()).strip("-")
    output = Path(args.output).expanduser().resolve() if args.output else plan_dir / f"deviation-{safe_set}-{args.deviation_id.lower()}.html"
    template = Path(__file__).resolve().parents[1] / "assets" / "deviation-detail.html"
    title = f"{selected.get('id', args.deviation_id)} · {selected.get('summary', 'Deviation')} - PlanForge"
    payload = {"project": project, "deviation": selected}
    rendered = template.read_text(encoding="utf-8").replace("__TITLE__", html.escape(title)).replace("__PAYLOAD__", serialize(payload))
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(rendered, encoding="utf-8")
    print(output)


if __name__ == "__main__":
    main()
