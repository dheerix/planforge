# PlanForge AI Wins — Deviation Detection

This example package captures two real PlanForge findings for a future AI-wins announcement. The dashboard is generated from the same project snapshot that records the deviations.

Dashboard outputs:

- [Workspace project launcher](./planforge-workspace-launcher.html)
- [Parked appraisal project dashboard](./parked-appraisal-signal-widget.html)
- [Parked appraisal DEV-001 detail](./parked-appraisal-signal-dev-001.html)
- [TIAH DEV-002 detail](./parked-appraisal-signal-dev-002.html)
- [Leads-only Add to Parked / TIAH dashboard](./leads-only-add-to-parked-tech-lead-dashboard.html)
- [Combined AI-wins dashboard](./planforge-ai-wins-dashboard.html)

The parked appraisal dashboard and finding pages are generated from the
project output package. They include the static snapshot fallback for sharing
and the live-mode hooks used by the local PlanForge API when served by the
development preview.

The workspace launcher is the front door for multiple project views. Serve it
with the PlanForge workspace server so it can load the workspace registry; a
direct `file://` opening intentionally shows a server-required message.

## Use case 1 — Parked appraisal signal contract drift

PlanForge identified a cross-repository semantic mismatch in the Parked appraisal flow:

- `parkedStatus` described the product state in one part of the flow.
- `inventoryFilter` was the canonical request contract for listing behavior.
- The mismatch could have produced inconsistent filtering and classification across services and UI.

PlanForge surfaced the deviation while comparing the frozen plan, repository projections, and implementation evidence. The tech lead could resolve the contract before it became an integration problem.

Evidence:

- [Parked appraisal signal project](https://linear.app/openlane/project/leads-parked-appraisal-signal-clarity-01b0ecc97afa/overview)

## Use case 2 — TIAH deferred-inspection recovery gap

Product required that creating a Lead through TIAH stop automatically creating an active Inspection. PR #412 implemented that immediate behavior.

PlanForge found the missing lifecycle requirement:

- If the inspection request is never persisted, a later Add to Parked action has nothing to recover.
- The implementation satisfied the immediate product behavior but lost the deferred workflow’s recovery path.
- The tech lead resolved the deviation by retaining the inspection data without linking it as active, or marking it inactive/deleted, until Add to Parked is explicitly selected.

Evidence:

- [PR #412](https://github.com/kar-dmp/leads-service/pull/412)
- [Leads-only Add to Parked project](https://linear.app/openlane/project/leads-only-add-to-parked-when-a-user-chooses-it-b88791990c4e/overview)

## Included snapshots

- [Parked appraisal project widget input](./parked-appraisal-signal-project-widget-input.json)
- [Leads-only Add to Parked widget input](./leads-only-add-to-parked-project-widget-input.json)
- [Combined AI-wins widget input](./ai-wins-dashboard-input.json)

## What these examples demonstrate

PlanForge is not only checking whether implementation follows a ticket. It is comparing frozen intent, cross-repository contracts, lifecycle assumptions, and implementation evidence to identify risks that can remain invisible when each repository is reviewed in isolation.

The two findings represent different deviation classes:

1. Contract/terminology drift across repositories.
2. A missing persistence and recovery path in a deferred workflow.
