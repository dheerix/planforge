#!/usr/bin/env python3
"""Render a local PlanForge project delivery widget from a JSON snapshot."""

from __future__ import annotations

import argparse
import html
import json
import re
from pathlib import Path


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Render a PlanForge project delivery widget from a JSON snapshot."
    )
    parser.add_argument("--plan-dir", help="PlanForge output directory containing project-widget-input.json.")
    parser.add_argument("--input", help="Path to the project snapshot JSON.")
    parser.add_argument("--output", help="Path to write the standalone HTML file.")
    parser.add_argument(
        "--title",
        default=None,
        help="Optional page title override. Defaults to '<project name> - PlanForge'.",
    )
    parser.add_argument(
        "--deviation-analysis",
        default=None,
        help="Optional deviation-analysis.json to embed as the read-only deviations panel.",
    )
    return parser.parse_args()


def serialize_payload(payload: object) -> str:
    """Keep embedded JSON safe from ending the application/json script element."""
    return (
        json.dumps(payload, ensure_ascii=False)
        .replace("&", "\\u0026")
        .replace("<", "\\u003c")
        .replace(">", "\\u003e")
        .replace("\u2028", "\\u2028")
        .replace("\u2029", "\\u2029")
    )


def main() -> None:
    args = parse_args()
    plan_dir = Path(args.plan_dir).expanduser().resolve() if args.plan_dir else None
    if not plan_dir and not args.input:
        raise SystemExit("Provide --plan-dir or --input")

    input_path = Path(args.input).expanduser().resolve() if args.input else plan_dir / "project-widget-input.json"
    if args.output:
        output_path = Path(args.output).expanduser().resolve()
    else:
        payload = json.loads(input_path.read_text(encoding="utf-8")) if input_path.is_file() else {}
        project = payload.get("project") or {}
        feature_id = str(project.get("featureId") or "project-delivery") if isinstance(project, dict) else "project-delivery"
        safe_feature_id = re.sub(r"[^a-z0-9]+", "-", feature_id.lower()).strip("-") or "project-delivery"
        output_path = (plan_dir or input_path.parent) / f"{safe_feature_id}-widget.html"
    template_path = Path(__file__).resolve().parents[1] / "assets" / "project-delivery-widget.html"

    if not input_path.is_file():
        raise SystemExit(f"Project snapshot not found: {input_path}")
    if not template_path.is_file():
        raise SystemExit(f"Widget template not found: {template_path}")

    payload = json.loads(input_path.read_text(encoding="utf-8"))
    if not isinstance(payload, dict):
        raise SystemExit("Project snapshot root must be a JSON object")

    if args.deviation_analysis:
        analysis_path = Path(args.deviation_analysis).expanduser().resolve()
        analysis = json.loads(analysis_path.read_text(encoding="utf-8"))
        if not isinstance(analysis, dict) or not isinstance(analysis.get("deviations"), list):
            raise SystemExit("Deviation analysis must contain a deviations array")
        project = payload.get("project") or {}
        analysis_plan = analysis.get("plan") or {}
        if not isinstance(analysis_plan, dict) or not analysis_plan.get("planId") or analysis_plan.get("planVersion") is None:
            raise SystemExit("Deviation analysis must include planId and planVersion")
        if isinstance(project, dict):
            if project.get("featureId") and analysis_plan.get("planId") != project.get("featureId"):
                raise SystemExit("Deviation analysis plan identity does not match the project snapshot")
            if project.get("planVersion") is None:
                raise SystemExit("Project snapshot must include planVersion when embedding deviation analysis")
            if analysis_plan.get("planVersion") != project.get("planVersion"):
                raise SystemExit("Deviation analysis plan version does not match the project snapshot")
        payload["deviationAnalysis"] = {
            "plan": analysis_plan,
            "warnings": analysis.get("warnings", []),
            "sourceArtifacts": analysis.get("sourceArtifacts", {}),
        }
        payload["deviations"] = [
            {
                "id": item.get("id"),
                "findingSet": analysis_path.parent.name,
                "kind": item.get("severity", "medium"),
                "severity": item.get("severity", "medium"),
                "title": item.get("summary", item.get("id", "Deviation")),
                "detail": item.get("actual", "No actual evidence provided."),
                "summary": item.get("summary", item.get("id", "Deviation")),
                "expected": item.get("expected"),
                "actual": item.get("actual"),
                "impact": item.get("impact"),
                "recommendation": item.get("recommendation"),
                "owner": item.get("owner"),
                "status": item.get("status", "open"),
                "evidenceLinks": item.get("evidenceLinks", []),
            }
            for item in analysis["deviations"]
        ]

    project = payload.get("project") or {}
    project_name = str(project.get("name") or "Project delivery") if isinstance(project, dict) else "Project delivery"
    title = args.title or f"{project_name} - PlanForge"
    template = template_path.read_text(encoding="utf-8")
    rendered = template.replace("__TITLE__", html.escape(title)).replace(
        "__PAYLOAD__", serialize_payload(payload)
    )

    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(rendered, encoding="utf-8")
    print(output_path)


if __name__ == "__main__":
    main()
