# Project Intake Checklist

Use this checklist before feature-level planning starts.

## Required intake fields
- Linear project name and summary
- Confirmed features
- Feature status: `identified`, `in_refinement`, `frozen`, or `ticketed`
- Frontend impact per feature
- Backend impact per feature
- Proposed repos in scope per feature
- Explicit out-of-scope items
- Missing context or blockers

## Intake workflow
1. Read the Linear project description.
2. Read linked docs and related issues.
3. If any linked frontend design artifact is missing or inaccessible, including Figma, Google Drive files, docs, or image links, ask the user for screenshots and treat frontend planning as blocked until screenshots are provided or explicitly unavailable.
4. Infer a first-pass feature inventory.
5. Propose repo coverage and ownership by feature.
6. Ask the user to add missing repos, remove wrong repos, and mark exclusions.
7. Stop and wait for confirmation before starting feature refinement.

## Interaction rule
- Intake is its own stage. End with questions and stop.
- Do not inspect repos, refine a feature, or draft diagrams in the same response as intake.

## Intake output format
Use a compact table or bullet list that captures:

| Feature | Status | FE | BE | Repos | Out of Scope | Open Questions |
| --- | --- | --- | --- | --- | --- | --- |

## Confirmation gate
Do not move into feature planning until the user confirms:
- the feature list is correct
- repo coverage is correct enough to inspect code
- the obvious out-of-scope items are captured
- any inaccessible design artifacts have been replaced with screenshots or explicitly marked missing
- the next feature to refine has been chosen

## Required prompt format
End the intake response with a direct numbered question block. Use explicit questions, not optional phrasing. At minimum ask:
1. Is the feature list above correct enough to start?
2. Which repos are in scope for frontend and backend?
3. Are the listed out-of-scope items correct?
4. If any referenced design artifact is inaccessible, can you provide screenshots now?
Do not continue frontend planning until this is answered.
When relevant, name the inaccessible artifact explicitly, for example: "The Google Drive design examples are inaccessible here. Can you provide screenshots now?"
5. Which feature should be refined first?
After asking these questions, stop and wait for the user's reply.
