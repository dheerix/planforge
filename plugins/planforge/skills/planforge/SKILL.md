---
name: planforge
description: Turn a Linear project into a confirmed feature inventory, frozen feature-by-feature technical plans, Mermaid design artifacts, and final Linear docs/issues. Use when Codex needs to analyze project scope, confirm repos and frontend/backend ownership, refine one feature at a time from rough story to concrete implementation planning, and create traceable planning outputs without writing product code.
---

# PlanForge

## Overview
Use this skill to move from project context to implementation-ready planning artifacts. Keep the workflow feature-by-feature, require explicit confirmation at each freeze gate, and stop after writing the final planning outputs back to Linear.
This skill must behave as a staged, user-in-the-loop planning session. Ask explicit questions, stop after each gated question block, and wait for the user's answer before moving to the next stage.

## Existing Frozen Project Fast Path

Use this fast path when the user asks to regenerate machine plans, repository outputs, or the local project widget for a project that is already frozen in Linear. This path is intentionally not a second planning flow.

## Project-scoped control-plane workspace

After the project identity and frozen `planId`/`planVersion` are confirmed, initialize one central control-plane workspace for the project. Ask for a workspace root only when it cannot be inferred from the user's confirmed repository paths. Create `.planforge/projects/<planId>/` under that root and keep the SQLite operational state in `state/planforge.sqlite3`. This initialization is internal to the skill; users invoke it through prompts and never need to run the initializer directly.

- Keep the central workspace separate from affected repository checkouts.
- Store the frozen plan, generated dashboard inputs, evidence snapshots, approvals, sync state, and audit events in the project workspace.
- Keep mutable SQLite files local and ignored by Git by default.
- Write only immutable execution projections such as `.planforge/<planId>/execution-plan.yaml` and `tickets.md` into affected repositories.
- Reuse an existing project workspace when the `planId` and `planVersion` match; reject a conflicting plan version rather than silently mixing state.
- Persist evidence snapshots, deviation state, status events, approval requests, sync runs, and audit events through [scripts/record_control_plane_state.py](scripts/record_control_plane_state.py) only after their schema and approval rules have been validated.
- Treat approval requests as a state machine (`proposed`, `approved`, `rejected`, `expired`, `executed`, `failed`); require a human approval before any external action and record the result even when the external action is intentionally disabled.

## Workspace project discovery

Use this path when the user asks PlanForge to open a workspace, list projects,
or show which project views are available. This is a workspace index, not a
merged project dashboard.

- Accept the workspace root from the user's prompt; if it is already known from
  the current task, reuse it.
- Execute [scripts/discover_workspace.py](scripts/discover_workspace.py)
  internally with that root. Users invoke this through prompts and do not run
  the script directly.
- Report the central registry path, every discovered project, its `planId`,
  `planVersion`, health, blockers, deviations, sync time, and discovery state.
- Preserve `ready`, `state_only`, `missing`, and invalid-project warnings;
  never silently omit a previously registered project.
- Keep each project's SQLite state and plan artifacts in its own project scope.
- Until the workspace API and launcher are available, stop after presenting the
  discovered project index and say that project navigation is the next phase.

Prompt examples:

```text
Use $planforge in this workspace and list the available project views.
Workspace root: <workspace root>
```

```text
Use $planforge in this workspace and show me the project registry.
```

- Accept a Linear project URL or project ID, plus a workspace root for repository-local outputs. If the user supplied these in the current conversation, reuse them.
- Use Linear to verify the project is frozen and resolve the canonical `planId` and `planVersion`. Do not reopen intake, repository confirmation, solutioning, estimates, or freeze questions.
- Initialize or reuse the central project control-plane workspace with [scripts/initialize_project_workspace.py](scripts/initialize_project_workspace.py) after identity resolution. Pass the confirmed workspace root, `planId`, `planVersion`, project ID, and workspace ID when available. Report the SQLite workspace path and reject plan-version conflicts.
- Locate the existing PlanForge output directory. Prefer the package containing `freeze-manifest.json`; for older packages, use the existing `generated/execution-plan.yaml` archive.
- For a machine-plan request, execute [scripts/regenerate_machine_plan.rb](scripts/regenerate_machine_plan.rb) through the terminal with `--plan-dir` and `--workspace-root`. Do not merely print the command.
- For a widget request, execute [scripts/render_project_widget.py](scripts/render_project_widget.py) through the terminal with `--plan-dir`; use `--output` only when the user specifies the HTML filename.
- Report the resolved `planId`/`planVersion`, command result, central output, repository-local output status, and HTML path. Surface stderr and failures instead of claiming completion.
- Do not pass `--skip-missing-repositories` unless the user explicitly authorizes it or the frozen plan documents the missing checkout as an approved exception. Report every skipped repository.
- If no local PlanForge output package exists, use the frozen Linear artifacts to identify the feature and ask only for the output/workspace path needed to execute; do not restart the full staged workflow.

Chat triggers:

- "Use $planforge fast path to regenerate machine plans for this frozen Linear project: <URL>. Workspace root: <PATH>."
- "Use $planforge fast path to regenerate the local delivery widget for this frozen Linear project: <URL>. PlanForge output: <PATH>."
- "Regenerate both machine plans and the local HTML widget for the existing frozen project <URL>."

## Workflow

### 1. Start from Linear context
- Read the Linear project description first.
- Read linked Linear docs, related issues, and obvious dependencies next.
- If Linear cannot be accessed through available tooling or the in-app browser, explicitly say so and ask the user to paste the project or ticket body, linked doc excerpts, and any relevant issue IDs manually.
- If Linear references any frontend design artifact that is missing or not accessible, including Figma, Google Drive files, docs, or image links, explicitly ask the user for screenshots and treat frontend planning as blocked until screenshots are provided or the user confirms none are available.
- After screenshots are provided, analyze them to identify screens, states, components, and notable interaction patterns before asking frontend follow-ups.
- Use that screenshot analysis to drive component inventory questions, including whether new shared design-system components are required.
- Ask for repo hints only if Linear context is not enough to identify likely codebases.
- Inspect only the repos the user confirms are in scope.
- If a blocking question is raised in this stage, stop after asking it. Do not continue into intake, repo inspection, or frontend assumptions in the same response.

### 2. Build the project intake
- Produce a feature inventory with frontend/backend involvement, likely repos, out-of-scope notes, and open questions.
- State which findings came from Linear context versus repo inspection.
- Use [references/intake-checklist.md](references/intake-checklist.md) for the required intake fields and confirmation gate.
- Once the user confirms the affected repositories and a workspace root is known, prepare the central project-scoped control-plane workspace. Do not initialize SQLite until the canonical project identity and frozen plan version are available.
- End intake with an explicit numbered confirmation block. Do not leave screenshot requests, repo confirmation, or next-feature selection as implied suggestions.
- Do not begin technical planning until the user confirms or corrects the intake.
- Stop after the intake question block. Do not inspect repos or refine a feature until the user replies.

### 3. Refine one feature at a time
- Propose a feature order after intake and let the user choose the next feature to freeze.
- Ask the user for a rough story or user-flow summary for that feature.
- Inspect the confirmed repos for existing pages, routes, APIs, services, contracts, persistence surfaces, and related flows.
- Return a refined story plus current-state findings before drafting designs.
- After presenting current-state findings, explicitly ask the user to confirm or correct those findings and any repo, ownership, or surface assumptions.
- Use a direct confirmation question block, not passive prose.
- Require confirmation on the refined story.
- Stop after the findings confirmation block. Do not draft diagrams or solutioning until the user replies.

### 4. Draft the feature design pack
- Use [assets/frozen-feature-template.md](assets/frozen-feature-template.md) as the required section order.
- Generate a three-part Markdown + Mermaid pack:
  - architecture/context diagram
  - sequence diagram
  - contract/class detail diagram
- Use [references/diagram-guidelines.md](references/diagram-guidelines.md) for diagram rules and Mermaid patterns.
- Keep the first draft high-level. Do not invent fields, schema changes, or low-level wire details until the user confirms them.

### 5. Run technical solutioning
- Ask targeted questions on frontend behavior, backend processing, data/storage, contracts, failure handling, auth, rollout, and observability.
- Validate whether new frontend CTAs require analytics events and identify the repository's configured analytics provider before naming one.
- Validate observability and analytical-data requirements against the confirmed repositories; do not assume a vendor or platform.
- Validate the existing real-time or asynchronous mechanisms and their producer/consumer paths whenever the feature has real-time or async behavior; do not assume a protocol or broker.
- Ask the user to confirm or correct those assumptions explicitly before writing them into the feature plan, implementation decisions, tickets, or final Linear doc.
- Use [references/solutioning-checklist.md](references/solutioning-checklist.md) to drive follow-ups and freeze readiness.
- When multiple valid approaches exist, present 2-3 alternatives with tradeoffs and recommend one.
- After the frontend solution is explored, explicitly ask the user to confirm the frontend scope, surfaces, component assumptions, and any screenshot-derived conclusions before moving deeper into backend and data decisions.
- Ask those frontend and design-system follow-ups as direct questions. Do not collapse them into a summary paragraph.
- After each confirmed decision, update the refined story, diagrams, and feature plan.
- Stop after the frontend question block and wait for the user's answers before continuing to backend, data, contracts, or ticket slicing.

### 6. Freeze and write Linear
- Before freeze, produce Codex estimates for the feature and any clearly separate estimate buckets such as frontend, backend, platform, or shared design-system work.
- Ask the user to confirm or correct those Codex estimates explicitly.
- Stop after the estimates question block and wait for the user's reply before finalizing artifacts.
- Freeze only after the user explicitly confirms the final feature artifacts.
- Keep Linear as the system of record.
- After freeze, generate one central `execution-plan.yaml` from the confirmed feature artifacts.
- Generate one repository-scoped execution-plan projection and `tickets.md` pack for each confirmed repository in scope.
- Write the same repository-scoped projection directly into each affected repository under `.planforge/<planId>/execution-plan.yaml` and `.planforge/<planId>/tickets.md`, so implementation agents do not depend on the PlanForge checkout being open or accessible.
- Keep the central output and nested repository projections as an audit archive; repository-local projections are the primary implementation input and must carry the same `planId` and `planVersion`.
- Keep the central plan authoritative: repository projections must carry the same `planId` and `planVersion` and may not introduce shared decisions.
- After the user confirms the final feature artifacts, assemble the internal normalized freeze manifest from those confirmed decisions; the user does not author this manifest manually. Follow [references/freeze-orchestration.md](references/freeze-orchestration.md).
- PlanForge invokes [scripts/freeze_execution_plan.rb](scripts/freeze_execution_plan.rb) internally with that manifest as input and the confirmed workspace root. The user does not run Ruby commands or author the manifest. The helper generates the central plan, repository projections, repository-local `.planforge/<planId>/` outputs, validates each artifact, then validates the complete set before PlanForge presents planning outputs as complete. Missing confirmed repositories are errors unless PlanForge explicitly records them as skipped. Use [scripts/test_execution_plan_set.rb](scripts/test_execution_plan_set.rb) only when developing or testing the skill. Use [references/execution-plan-contract.md](references/execution-plan-contract.md) and [assets/execution-plan-template.yaml](assets/execution-plan-template.yaml).
- After the frozen plan is generated and its identity is known, invoke [scripts/initialize_project_workspace.py](scripts/initialize_project_workspace.py) internally to create or reuse `<workspace-root>/.planforge/projects/<planId>/state/planforge.sqlite3`. Store the project identity in the database and report the central control-plane workspace alongside the repository projections.
- The freeze also saves the normalized manifest as `freeze-manifest.json` beside the central output so machine plans can be regenerated without repeating the conversational confirmation gates.
- Create or update the project index doc using [assets/project-index-template.md](assets/project-index-template.md).
- Create or update the frozen feature doc using [assets/frozen-feature-template.md](assets/frozen-feature-template.md).
- Create one parent issue using [assets/linear-parent-issue-template.md](assets/linear-parent-issue-template.md).
- Create child issues using [assets/linear-child-issue-template.md](assets/linear-child-issue-template.md).
- Preserve traceability from the project index to the feature doc to the parent issue to each child issue.
- Stop after planning outputs. Do not generate code, branches, migrations, or implementation stubs unless the user explicitly asks outside this skill.

### 7. End-of-run browser handoff
- After the frozen feature doc and Linear tickets are complete, ask one final explicit yes/no option question: "Do you want to view this in web format?"
- Treat that question as part of the required skill flow, not as an optional extra note.
- If the user says no, stop after confirming that the planning artifacts are complete.
- If the user says yes, render the frozen output package into a static HTML page.
- Reuse [assets/frozen-output-view.html](assets/frozen-output-view.html) and generate the final page with `scripts/render_frozen_output_html.py`.
- Build the payload from the same frozen artifact content you would show in chat: story summary, current-state findings, confirmed scope, exclusions, diagrams, parent issue, child tickets, and warnings.
- Include the central execution plan and repository projections in the payload as `executionPlan`.
- Include confirmed plan-to-repository or plan-to-PR findings in the payload as `deviations`, with category, severity, status, evidence links, impact, owner, and recommended action.
- Include confirmed Codex estimates in that payload and render them as a dedicated `Estimates` tab in the HTML view.
- Render the architecture, sequence, and contract diagrams as inline SVG in that page. Mermaid source can remain available as a secondary reference, but the primary browser view should be visual.
- Write the HTML file to a workspace or temporary output path, not into the skill assets.
- Prefer serving the generated page through `scripts/serve_frozen_output.py` on `127.0.0.1` and open the returned localhost URL in the Browser plugin.
- If the Browser plugin is unavailable or localhost preview launch fails, return the absolute HTML path to the user instead of claiming the page was opened.
- Keep the HTML view read-only. It is a presentation surface, not a second editing workflow.
- Also generate one read-only project delivery widget per project using [assets/project-delivery-widget.html](assets/project-delivery-widget.html) and [scripts/render_project_widget.py](scripts/render_project_widget.py). Key the widget by the same `Feature ID`/`planId` and `planVersion`, and include repository cards, task status, estimates, pull requests, phases, health, blockers, and deviations.
- Until Linear embedding is available, write the widget to a workspace or temporary output path and serve it locally with [scripts/serve_frozen_output.py](scripts/serve_frozen_output.py).

## Operating Rules
- Treat one feature as one frozen technical plan.
- Keep presentation inside Codex in Markdown + Mermaid.
- If repo access is missing, pause and ask for the missing repo or context instead of guessing.
- If no linked docs or issues exist in Linear, state that explicitly and proceed with the project description plus user follow-up.
- Keep child ticket slicing hybrid by subsystem or concern while preserving end-to-end feature traceability.
- Never create Linear tickets before the freeze gate is satisfied.
- Linear remains the canonical planning hub; machine-readable repository artifacts are execution projections, not competing plans.
- If the central plan changes after freeze, increment `planVersion`, regenerate all projections and ticket packs, and re-run validation before execution resumes.
- Prefer repo facts over assumptions. Label assumptions clearly when code or project context does not resolve them.
- Run in strict stage order: intake -> intake confirmation -> repo findings -> findings confirmation -> frontend questions -> frontend confirmation -> backend/data questions -> final freeze.
- Run in strict stage order: intake -> intake confirmation -> repo findings -> findings confirmation -> frontend questions -> frontend confirmation -> backend/data questions -> estimates -> estimates confirmation -> final freeze.
- Ask only the questions needed for the current stage. Do not pre-answer future stages in the same response.
- After any explicit question block, stop and wait. Do not continue unless the user answers or explicitly authorizes you to proceed with assumptions.
- Treat inaccessible frontend design artifacts as blockers for frontend planning, not as optional context.

## Outputs
- Project intake: feature inventory, frontend/backend classification, proposed repo coverage, out-of-scope list, and missing-context questions.
- Frozen feature doc: problem and user story, current-state repo findings, confirmed scope, exclusions, architecture/context diagram, sequence diagram, contract/class detail, implementation decisions, resolved questions, Codex estimates, and ticket mapping.
- Machine-readable execution plan: versioned central execution contract plus repository-scoped projections containing ownership, dependencies, workflow phases, skills, trust gates, acceptance-criteria mappings, artifacts, estimates, and exceptions.
- Repository-local execution plan: the same repository-scoped projection and ticket pack under `.planforge/<planId>/` in each affected repository for direct Codex consumption.
- Frozen manifest: the normalized, versioned input used to regenerate machine plans for the same Linear feature.
- Parent issue: feature objective, repos/systems touched, linked frozen artifacts, dependency summary, and implementation outcome.
- Child issues: why, exact implementation slice, repos/components/services touched, dependencies, acceptance criteria, and non-goals.
- Project delivery widget: one project-scoped read-only view keyed by the canonical feature ID, with repository execution, estimates, pull requests, health, and deviations.

## Resources
- Read [references/intake-checklist.md](references/intake-checklist.md) during project intake.
- Read [references/diagram-guidelines.md](references/diagram-guidelines.md) before producing or revising Mermaid diagrams.
- Read [references/solutioning-checklist.md](references/solutioning-checklist.md) before freeze and ticket creation.
- Reuse the templates in `assets/` instead of inventing document structure each time.
- Use [scripts/render_frozen_output_html.py](scripts/render_frozen_output_html.py), [scripts/serve_frozen_output.py](scripts/serve_frozen_output.py), and [assets/frozen-output-view.html](assets/frozen-output-view.html) for the browser-friendly frozen output handoff.
- Use [scripts/render_project_widget.py](scripts/render_project_widget.py), [scripts/serve_frozen_output.py](scripts/serve_frozen_output.py), and [assets/project-delivery-widget.html](assets/project-delivery-widget.html) for the local project delivery view.
- Use [scripts/regenerate_machine_plan.rb](scripts/regenerate_machine_plan.rb) to regenerate machine plans from the saved frozen manifest without re-running the planning gates.

## Example Triggers
- "Use $planforge to turn this Linear project into a feature inventory and confirm the repos."
- "Use $planforge to freeze feature 2 from this Linear project and draft the final Linear tickets."
- "Use $planforge to refine this rough story against the repo and produce the first Mermaid design pack."
