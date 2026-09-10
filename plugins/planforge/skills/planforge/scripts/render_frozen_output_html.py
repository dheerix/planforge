#!/usr/bin/env python3
"""Render a PlanForge frozen output payload to a standalone HTML file."""

from __future__ import annotations

import argparse
import html
import json
from pathlib import Path


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Render a PlanForge frozen output payload to a standalone HTML page."
    )
    parser.add_argument("--input", required=True, help="Path to the frozen output JSON payload.")
    parser.add_argument("--output", required=True, help="Path to write the rendered HTML file.")
    parser.add_argument(
        "--title",
        default=None,
        help="Optional page title override. Defaults to '<planName> - PlanForge'.",
    )
    parser.add_argument(
        "--deviation-analysis",
        default=None,
        help="Optional deviation-analysis.json to embed as the read-only deviations panel.",
    )
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    input_path = Path(args.input).expanduser().resolve()
    output_path = Path(args.output).expanduser().resolve()
    template_path = Path(__file__).resolve().parents[1] / "assets" / "frozen-output-view.html"

    payload = json.loads(input_path.read_text(encoding="utf-8"))
    if args.deviation_analysis:
        analysis_path = Path(args.deviation_analysis).expanduser().resolve()
        analysis = json.loads(analysis_path.read_text(encoding="utf-8"))
        if not isinstance(analysis, dict) or not isinstance(analysis.get("deviations"), list):
            raise SystemExit("Deviation analysis must contain a deviations array")
        execution_plan = payload.get("executionPlan") if isinstance(payload, dict) else None
        analysis_plan = analysis.get("plan") or {}
        if isinstance(execution_plan, dict) and (
            analysis_plan.get("planId") != execution_plan.get("planId")
            or analysis_plan.get("planVersion") != execution_plan.get("planVersion")
        ):
            raise SystemExit("Deviation analysis plan identity does not match the frozen output payload")
        payload["deviations"] = analysis["deviations"]
        payload["deviationAnalysis"] = {
            "plan": analysis_plan,
            "warnings": analysis.get("warnings", []),
            "sourceArtifacts": analysis.get("sourceArtifacts", {}),
        }
    plan_name = str(payload.get("planName") or "PlanForge output")
    title = args.title or f"{plan_name} - PlanForge"
    template = template_path.read_text(encoding="utf-8")

    rendered = (
        template.replace("__TITLE__", html.escape(title)).replace(
            "__PAYLOAD__", serialize_payload(payload)
        )
    )

    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(rendered, encoding="utf-8")
    print(output_path)


def serialize_payload(payload: object) -> str:
    """Preserve JSON content while keeping the embedded script tag safe."""
    return (
        json.dumps(payload, ensure_ascii=False)
        .replace("&", "\\u0026")
        .replace("<", "\\u003c")
        .replace(">", "\\u003e")
        .replace("\u2028", "\\u2028")
        .replace("\u2029", "\\u2029")
    )


if __name__ == "__main__":
    main()
