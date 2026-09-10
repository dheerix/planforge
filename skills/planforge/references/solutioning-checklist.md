# Technical Solutioning Checklist

Use this checklist after the refined story is confirmed and before the feature is frozen.

## Topics to cover
- Frontend behavior and user states
- Event tracking with Segment for new UI CTAs
- Ignite component requirements
- Backend processing steps
- Data/storage implications
- Contracts between systems
- Event production and consumption paths
- Failure modes and retries
- Auth and authorization
- Honeycomb integration
- Snowflake integration
- Rollout or migration strategy
- Observability and supportability

## Questions to drive
- What is the exact user action and visible result?
- Which existing frontend surfaces or components should be reused or extended?
- Should new or changed UI CTAs emit Segment events by default, and if so which exact events are required?
- If screenshots were provided instead of live Figma access, what components, states, and flows are visible in those screenshots?
- Are any new Ignite components required to be built?
- Which existing backend routes, services, workers, or jobs are closest to this flow?
- What new or changed contracts are required?
- What data is created, updated, or read?
- Does this flow require SSE, SignalR, or Pulsar, and which components produce versus consume each event or stream?
- What should happen on validation failure, downstream failure, or partial success?
- Should this backend flow emit Honeycomb telemetry, and what spans, attributes, or markers are required?
- Should this backend flow write to or depend on Snowflake, and if so what data shape or downstream contract is required?
- Are feature flags, staged rollout, or backward compatibility required?
- What logs, metrics, traces, or alerts are needed?

## Special handling
- If any linked frontend design artifact is missing or inaccessible, including Figma, Google Drive files, docs, or image links, explicitly ask the user for screenshots and treat frontend planning as blocked until screenshots are provided or explicitly unavailable.
- Analyze those screenshots to list visible surfaces, reusable components, missing components, and ambiguous states that still need confirmation.
- Treat Segment for new frontend CTAs as the default assumption, but ask the user to confirm or correct it before adding Segment requirements to the plan doc or tickets.
- Ask the Ignite component question immediately after the frontend questions.
- If the answer is yes, record it in Notes and Requirements as an explicit Ignite-specific requirement.
- Call out that Ignite work should be estimated separately from the feature's main frontend/backend implementation estimate.
- After the frontend and Ignite questions are answered, explicitly ask the user to confirm the frontend scope and component assumptions before moving on.
- Frontend solutioning is its own stage. Stop after the frontend question block and wait for the user's answers before continuing.
- Treat Honeycomb and Snowflake as default backend assumptions, but ask the user to confirm or correct them before adding those integrations to the plan doc, implementation decisions, contracts, or tickets.
- Treat SSE, SignalR, and Pulsar as default eventing assumptions for real-time or async features, but ask the user to confirm or correct the exact producers, consumers, topics, and delivery paths before adding them to the plan doc, diagrams, contracts, or tickets.

## Required frontend question block
After frontend analysis and before backend deep-dives, ask a direct question block. At minimum cover:
1. Are the identified frontend surfaces and user states correct?
2. If design files were inaccessible, do the screenshot-derived component assumptions look correct?
3. Which existing frontend components should be reused or extended?
4. Should new or changed UI CTAs emit Segment events, and if so which exact events should be captured?
5. Are any new Ignite components required to be built?
6. If yes, what should be captured as Ignite-specific notes or requirements, and should that work be estimated separately?
7. Can frontend scope be considered confirmed so backend and data design can continue?
Do not proceed into frontend planning without either screenshots or an explicit user statement that none are available.
Name the inaccessible artifact directly when asking, rather than referring to design access generically.
After asking these questions, stop and wait for the user's reply.

## Required backend clarification block
Before freezing backend assumptions into the plan, ask a direct clarification block. At minimum cover:
1. Should this backend flow emit Honeycomb telemetry, and if so what spans or attributes matter?
2. Should this backend flow integrate with Snowflake, and if so what data or contract is expected?
3. Does this flow require SSE, SignalR, or Pulsar, and what exact producers and consumers are involved?
4. If Pulsar is involved, what topics are produced and consumed, and by which systems?
5. Are Honeycomb, Snowflake, SSE, SignalR, and Pulsar all real requirements here, or should any be excluded for this feature?
6. Can these backend observability, eventing, and data assumptions be considered confirmed for the final plan?
After asking these questions, stop and wait for the user's reply before writing Honeycomb, Snowflake, SSE, SignalR, or Pulsar into the plan doc, decisions, diagrams, contracts, or tickets.

## Alternatives format
When multiple options exist, present them as:
- `Option A`: short description, main benefit, main tradeoff
- `Option B`: short description, main benefit, main tradeoff
- `Recommendation`: choose one and explain why it best fits the current codebase and constraints

## Freeze readiness
Freeze only when all of these are true:
- rough story has been refined against real repo findings
- scope and exclusions are explicit
- diagram pack matches the latest confirmed decisions
- unresolved questions are either answered or clearly marked as blockers
- parent and child ticket slices are concrete enough to implement without fresh product discovery
