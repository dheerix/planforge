#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "fileutils"
require "net/http"
require "open3"
require "rbconfig"
require "tmpdir"
require "uri"

ROOT = File.expand_path("..", __dir__)
PLUGIN_ROOT = File.expand_path("../../plugins/planforge/skills/planforge", ROOT)
AGENTS_ROOT = File.expand_path("../../.agents/skills/planforge", ROOT)
REPO_ROOT = File.expand_path("../..", ROOT)
ANALYZER = File.join(__dir__, "analyze_deviations.rb")
COMPARATOR = File.join(__dir__, "compare_plan_evidence.rb")
HANDOFF = File.join(__dir__, "prepare_linear_handoff.rb")
REGENERATOR = File.join(__dir__, "regenerate_deviation_analysis.rb")
TRANSITIONS = File.join(__dir__, "validate_deviation_transitions.rb")
STATUS_HISTORY = File.join(__dir__, "validate_deviation_status_history.rb")
REPOSITORY_EVIDENCE = File.join(__dir__, "collect_repository_evidence.rb")
LINEAR_EVIDENCE = File.join(__dir__, "collect_linear_evidence.rb")
PULL_REQUEST_EVIDENCE = File.join(__dir__, "collect_pull_request_evidence.rb")
COMPARISON_INPUT = File.join(__dir__, "build_comparison_input.rb")
EVIDENCE_FRESHNESS = File.join(__dir__, "validate_evidence_freshness.rb")
PROJECT_INITIALIZER = File.join(__dir__, "initialize_project_workspace.py")
STATE_RECORDER = File.join(__dir__, "record_control_plane_state.py")
DYNAMIC_SERVER = File.join(__dir__, "serve_planforge.py")
VALIDATOR = File.join(__dir__, "validate_execution_plan_set.rb")
FROZEN_RENDERER = File.join(__dir__, "render_frozen_output_html.py")
WIDGET_RENDERER = File.join(__dir__, "render_project_widget.py")
DEVIATION_RENDERER = File.join(__dir__, "render_deviation_detail.py")

def fail!(message)
  abort "foundation smoke test failed: #{message}"
end

def expect_success(*args)
  stdout, stderr, status = Open3.capture3(RbConfig.ruby, *args)
  fail!("#{args.join(" ")} exited #{status.exitstatus}: #{stdout}#{stderr}") unless status.success?
  stdout
end

def expect_failure(label, *args)
  _stdout, _stderr, status = Open3.capture3(RbConfig.ruby, *args)
  fail!("expected failure for #{label}") if status.success?
end

def expect_python_success(*args)
  stdout, stderr, status = Open3.capture3("python3", *args)
  fail!("python3 #{args.join(" ")} exited #{status.exitstatus}: #{stdout}#{stderr}") unless status.success?
  stdout
end

def expect_python_failure(label, *args)
  _stdout, _stderr, status = Open3.capture3("python3", *args)
  fail!("expected failure for #{label}") if status.success?
end

def relative_files(root)
  Dir.glob(File.join(root, "**", "*")).select { |path| File.file?(path) && !path.include?("/__pycache__/") && !path.end_with?(".pyc") }.map { |path| path.delete_prefix("#{root}/") }.sort
end

source_root = File.join(REPO_ROOT, "skills", "planforge")
source_files = relative_files(source_root)
plugin_files = relative_files(PLUGIN_ROOT)
agents_files = relative_files(AGENTS_ROOT)
[ ["packaged plugin", plugin_files], [".agents", agents_files] ].each do |label, files|
  different_files = (source_files - files) + (files - source_files)
  fail!("maintained skill and #{label} file lists differ: #{different_files.join(", ")}") unless source_files == files
end
source_files.each do |relative|
  source = File.join(source_root, relative)
  [ ["packaged plugin", PLUGIN_ROOT], [".agents", AGENTS_ROOT] ].each do |label, root|
    copy = File.join(root, relative)
    fail!("maintained skill and #{label} differ at #{relative}") unless File.binread(source) == File.binread(copy)
  end
end

central = File.join(REPO_ROOT, "output", "parked-appraisal-signal-v2", "generated", "execution-plan.yaml")
projections = File.join(REPO_ROOT, "output", "parked-appraisal-signal-v2", "generated", "repositories")
expect_success(VALIDATOR, "--central", central, "--projections", projections)

durable_output = File.join(REPO_ROOT, "output", "parked-appraisal-signal-v2", "deviations", "tiah-add-to-parked")
durable_analysis = File.join(durable_output, "deviation-analysis.json")
durable_comment = File.join(durable_output, "linear-comment.md")
fail!("missing durable deviation analysis at #{durable_analysis}") unless File.file?(durable_analysis)
fail!("missing durable Linear comment at #{durable_comment}") unless File.file?(durable_comment)
durable_payload = JSON.parse(File.read(durable_analysis))
fail!("durable analysis has the wrong plan identity") unless durable_payload.dig("plan", "planId") == "parked-appraisal-signal-clarity"
fail!("durable analysis omitted provenance warning") unless durable_payload.fetch("warnings").any? { |warning| warning.include?("leads-only-add-to-parked") }
fail!("durable analysis omitted rule-set metadata") unless durable_payload.dig("ruleSet", "categories").include?("contract-drift")
fail!("durable analysis omitted status model") unless durable_payload.dig("statusModel", "statuses").include?("resolving")
contract_fixture = File.join(source_root, "scripts", "fixtures", "deviation-parked-contract-drift.json")
contract_output = Dir.mktmpdir("planforge-contract-test")
at_exit { FileUtils.remove_entry(contract_output) if File.exist?(contract_output) }
expect_success(ANALYZER, "--plan", central, "--evidence", contract_fixture, "--output-dir", contract_output)
contract_payload = JSON.parse(File.read(File.join(contract_output, "deviation-analysis.json")))
fail!("matching evidence unexpectedly raised a provenance warning") unless contract_payload.fetch("warnings").empty?
fail!("contract-drift finding was not preserved") unless contract_payload.dig("deviations", 0, "id") == "DEV-001"
expect_success(HANDOFF, "--analysis", File.join(contract_output, "deviation-analysis.json"), "--output-dir", contract_output)
handoff = JSON.parse(File.read(File.join(contract_output, "linear-handoff.json")))
fail!("handoff is not user-controlled") unless handoff.dig("postPolicy", "automaticPosting") == false
fail!("handoff lost Linear target") unless handoff.dig("target", "system") == "linear"

comparison_fixture = File.join(source_root, "scripts", "fixtures", "comparison-evidence.json")
Dir.mktmpdir("planforge-comparison-test") do |directory|
  expect_success(COMPARATOR, "--plan", central, "--evidence", comparison_fixture, "--output-dir", directory)
  comparison = JSON.parse(File.read(File.join(directory, "deviation-analysis.json")))
  fail!("comparison did not count all checks") unless comparison.dig("comparison", "checks") == 4
  fail!("comparison did not preserve matched checks") unless comparison.dig("comparison", "matched") == 2
  fail!("comparison did not produce two deviations") unless comparison.dig("comparison", "deviations") == 2
  regeneration_output = File.join(directory, "regenerated")
  expect_success(REGENERATOR, "--plan", central, "--evidence", comparison_fixture, "--output-dir", regeneration_output)
  regeneration_manifest = JSON.parse(File.read(File.join(regeneration_output, "regeneration-manifest.json")))
  fail!("regeneration manifest lost plan version") unless regeneration_manifest.dig("plan", "planVersion") == 2
  fail!("regeneration manifest omitted evidence hash") unless regeneration_manifest.dig("inputs", "evidence", "sha256").to_s.length == 64
  expect_failure("overwrite existing regeneration", REGENERATOR, "--plan", central, "--evidence", comparison_fixture, "--output-dir", regeneration_output)
end

Dir.mktmpdir("planforge-render-test") do |directory|
  frozen_payload_path = File.join(directory, "frozen-output.json")
  File.write(frozen_payload_path, JSON.pretty_generate(
    "planName" => "Parked appraisal signal clarity",
    "executionPlan" => { "planId" => "parked-appraisal-signal-clarity", "planVersion" => 2 },
    "deviations" => []
  ))
  frozen_html = File.join(directory, "frozen-output.html")
  expect_python_success(FROZEN_RENDERER, "--input", frozen_payload_path, "--output", frozen_html, "--deviation-analysis", File.join(contract_output, "deviation-analysis.json"))
  rendered_frozen = File.read(frozen_html)
  fail!("frozen renderer omitted deviation id") unless rendered_frozen.include?("DEV-001")
  fail!("frozen renderer omitted deviation analysis metadata") unless rendered_frozen.include?("deviationAnalysis")

  widget_html = File.join(directory, "project-widget.html")
  expect_python_success(WIDGET_RENDERER, "--plan-dir", File.join(REPO_ROOT, "output", "parked-appraisal-signal-v2"), "--output", widget_html, "--deviation-analysis", File.join(contract_output, "deviation-analysis.json"))
  rendered_widget = File.read(widget_html)
  fail!("widget renderer omitted deviation summary") unless rendered_widget.include?("Parked filtering used parkedStatus")
  fail!("widget did not include live API mode") unless rendered_widget.include?("/api/project") && rendered_widget.include?("liveRequested")
  fail!("widget did not include connected deviation detail") unless rendered_widget.include?("selectDeviation") && rendered_widget.include?("deviation-detail-panel")

  detail_html = File.join(directory, "deviation-detail.html")
  expect_python_success(DEVIATION_RENDERER, "--plan-dir", File.join(REPO_ROOT, "output", "parked-appraisal-signal-v2"), "--finding-set", "tiah-add-to-parked", "--deviation-id", "DEV-002", "--output", detail_html)
  rendered_detail = File.read(detail_html)
  fail!("deviation renderer omitted finding id") unless rendered_detail.include?("DEV-002")
  fail!("deviation renderer omitted live API mode") unless rendered_detail.include?("/api/deviations/") && rendered_detail.include?("liveRequested")
end

Dir.mktmpdir("planforge-foundation-test") do |directory|
  output_dir = File.join(directory, "deviations")
  evidence = File.join(source_root, "scripts", "fixtures", "deviation-tiah-add-to-parked.json")
  expect_success(ANALYZER, "--plan", central, "--evidence", evidence, "--output-dir", output_dir)

  analysis_path = File.join(output_dir, "deviation-analysis.json")
  comment_path = File.join(output_dir, "linear-comment.md")
  fail!("missing deviation-analysis.json") unless File.file?(analysis_path)
  fail!("missing linear-comment.md") unless File.file?(comment_path)

  analysis = JSON.parse(File.read(analysis_path))
  fail!("analysis lost plan identity") unless analysis.dig("plan", "planId") == "parked-appraisal-signal-clarity"
  fail!("analysis did not preserve evidence") unless analysis.dig("deviations", 0, "id") == "DEV-002"
  fail!("legacy status was not normalized") unless analysis.dig("deviations", 0, "status") == "resolving"
  fail!("legacy status was not preserved") unless analysis.dig("deviations", 0, "originalStatus") == "request_changes"
  fail!("analysis did not preserve typed evidence records") unless analysis.dig("deviations", 0, "evidenceRecords", 0, "kind") == "pull_request"
  comment = File.read(comment_path)
  fail!("comment omitted canonical plan reference") unless comment.include?("parked-appraisal-signal-clarity")
  fail!("comment omitted linked PR evidence") unless comment.include?("github.com/kar-dmp/leads-service/pull/412")

  malformed = File.join(directory, "malformed-evidence.json")
  malformed_payload = JSON.parse(File.read(evidence))
  malformed_payload["evidenceRecords"] = [{ "kind" => "database", "locator" => "not-supported" }]
  File.write(malformed, JSON.pretty_generate(malformed_payload))
  expect_failure("unsupported evidence kind", ANALYZER, "--plan", central, "--evidence", malformed, "--output-dir", File.join(directory, "invalid"))

  unsupported_category = File.join(directory, "unsupported-category.json")
  unsupported_payload = JSON.parse(File.read(evidence))
  unsupported_payload["category"] = "repository-specific-rule"
  File.write(unsupported_category, JSON.pretty_generate(unsupported_payload))
  expect_failure("unsupported deviation category", ANALYZER, "--plan", central, "--evidence", unsupported_category, "--output-dir", File.join(directory, "invalid-category"))

  previous = File.join(directory, "previous-analysis.json")
  current = File.join(directory, "current-analysis.json")
  File.write(previous, JSON.pretty_generate("deviations" => [{ "id" => "DEV-002", "status" => "detected" }]))
  File.write(current, JSON.pretty_generate("deviations" => [{ "id" => "DEV-002", "status" => "acknowledged" }]))
  expect_success(TRANSITIONS, "--previous", previous, "--current", current)
  File.write(current, JSON.pretty_generate("deviations" => [{ "id" => "DEV-002", "status" => "resolving" }]))
  resolved = File.join(directory, "resolved-analysis.json")
  File.write(resolved, JSON.pretty_generate("deviations" => [{ "id" => "DEV-002", "status" => "resolved" }]))
  expect_failure("invalid deviation transition", TRANSITIONS, "--previous", resolved, "--current", current)
  repository_plan = File.join(directory, "repository-plan.yaml")
  File.write(repository_plan, <<~YAML)
    planId: repository-evidence-smoke
    planVersion: 1
    status: frozen
    repositories:
      - id: planforge
        path: .
  YAML
  repository_output = File.join(directory, "repository-evidence.json")
  expect_success(REPOSITORY_EVIDENCE, "--plan", repository_plan, "--workspace-root", REPO_ROOT, "--output", repository_output)
  repository_evidence = JSON.parse(File.read(repository_output))
  snapshot = repository_evidence.dig("repositories", 0)
  fail!("repository evidence did not detect checkout") unless snapshot["available"] == true
  fail!("repository evidence omitted commit") unless snapshot.dig("git", "commit").to_s.length == 40
  fail!("repository evidence omitted provenance") unless snapshot.dig("evidenceRecords", 0, "kind") == "repository"

  linear_output = File.join(directory, "linear-evidence.json")
  linear_fixture = File.join(source_root, "scripts", "fixtures", "linear-evidence.json")
  expect_success(LINEAR_EVIDENCE, "--plan", central, "--input", linear_fixture, "--output", linear_output)
  linear_evidence = JSON.parse(File.read(linear_output))
  fail!("Linear evidence lost project identity") unless linear_evidence.dig("canonicalPlan", "projectId") == "3fd97447-9073-417b-8770-60ce81fe6d23"
  fail!("Linear evidence omitted issue record") unless linear_evidence.dig("evidenceRecords").any? { |record| record["locator"] == "DOS-439" }

  pull_request_output = File.join(directory, "pull-request-evidence.json")
  pull_request_fixture = File.join(source_root, "scripts", "fixtures", "pull-request-evidence.json")
  expect_success(PULL_REQUEST_EVIDENCE, "--plan", central, "--input", pull_request_fixture, "--output", pull_request_output)
  pull_request_evidence = JSON.parse(File.read(pull_request_output))
  fail!("PR evidence lost repository") unless pull_request_evidence.dig("evidenceRecords", 0, "repository") == "seller-service"
  fail!("PR evidence omitted review state") unless pull_request_evidence.dig("pullRequests", 0, "reviewDecision") == "changes_requested"

  unlinked_pull_request = File.join(directory, "unlinked-pr.json")
  File.write(unlinked_pull_request, JSON.pretty_generate(
    "pullRequests" => [{ "url" => "https://github.com/example/unknown/pull/1", "repository" => "unknown" }]
  ))
  expect_failure("unlinked pull request", PULL_REQUEST_EVIDENCE, "--plan", central, "--input", unlinked_pull_request, "--output", File.join(directory, "invalid-pr.json"))

  unified_checks = JSON.parse(File.read(comparison_fixture))
  unified_checks["checks"].each do |check|
    check["sourceIds"] = if check["category"] == "contract-drift"
                           ["linear"]
                         elsif check["category"] == "lifecycle-recovery-gap"
                           ["pull_request"]
                         else
                           []
                         end
  end
  unified_checks_path = File.join(directory, "unified-checks.json")
  File.write(unified_checks_path, JSON.pretty_generate(unified_checks))
  unified_repository_output = File.join(directory, "unified-repository-evidence.json")
  expect_success(REPOSITORY_EVIDENCE, "--plan", central, "--workspace-root", REPO_ROOT, "--output", unified_repository_output)
  unified_input = File.join(directory, "comparison-input.json")
  expect_success(COMPARISON_INPUT, "--plan", central, "--checks", unified_checks_path, "--linear", linear_output, "--repository", unified_repository_output, "--pull-request", pull_request_output, "--output", unified_input)
  unified_payload = JSON.parse(File.read(unified_input))
  fail!("unified input omitted sources") unless unified_payload["sources"].length == 3
  fail!("unified input omitted source reference") unless unified_payload.dig("checks", 0, "sourceIds") == ["linear"]
  freshness_fixture = File.join(directory, "freshness-input.json")
  File.write(freshness_fixture, JSON.pretty_generate(
    "plan" => { "planId" => "parked-appraisal-signal-clarity", "planVersion" => 2 },
    "sources" => [{ "id" => "linear", "retrievedAt" => "2026-09-07T12:00:00Z" }]
  ))
  expect_success(EVIDENCE_FRESHNESS, "--input", freshness_fixture, "--as-of", "2026-09-07T12:30:00Z", "--max-age-hours", "2")
  expect_failure("stale evidence", EVIDENCE_FRESHNESS, "--input", freshness_fixture, "--as-of", "2026-09-08T12:00:00Z", "--max-age-hours", "2")
  unified_analysis = File.join(directory, "unified-analysis")
  expect_success(COMPARATOR, "--plan", central, "--evidence", unified_input, "--output-dir", unified_analysis)
  unified_result = JSON.parse(File.read(File.join(unified_analysis, "deviation-analysis.json")))
  fail!("comparator did not expand source provenance") unless unified_result.dig("deviations", 0, "evidenceRecords").any? { |record| record["kind"] == "linear" }

  history_path = File.join(directory, "status-history.json")
  File.write(history_path, JSON.pretty_generate(
    "schemaVersion" => "1.0",
    "plan" => { "planId" => "parked-appraisal-signal-clarity", "planVersion" => 2 },
    "findingId" => "DEV-002",
    "initialStatus" => "detected",
    "events" => [
      { "from" => "detected", "to" => "resolving", "changedAt" => "2026-09-07T12:00:00Z", "actor" => { "type" => "user", "id" => "tech-lead" }, "reason" => "Owner has started the recovery work.", "evidenceRefs" => ["PR-412"] }
    ]
  ))
  expect_success(STATUS_HISTORY, "--analysis", durable_analysis, "--history", history_path)

  control_root = File.join(directory, "control-plane")
  initialized = JSON.parse(expect_python_success(PROJECT_INITIALIZER, "--workspace-root", control_root, "--plan-id", "parked-appraisal-signal-clarity", "--plan-version", "2", "--project-id", "linear-project"))
  fail!("project initializer omitted database") unless initialized["database"].end_with?("/planforge.sqlite3") && File.file?(initialized["database"])
  fail!("project initializer omitted workspace") unless File.file?(File.join(control_root, ".planforge", ".gitignore"))
  expect_python_success(PROJECT_INITIALIZER, "--workspace-root", control_root, "--plan-id", "parked-appraisal-signal-clarity", "--plan-version", "2", "--project-id", "linear-project")
  expect_python_failure("project plan version conflict", PROJECT_INITIALIZER, "--workspace-root", control_root, "--plan-id", "parked-appraisal-signal-clarity", "--plan-version", "3")
  database = initialized.fetch("database")
  record = ->(operation, payload) { expect_python_success(STATE_RECORDER, "--database", database, "--plan-id", "parked-appraisal-signal-clarity", "--plan-version", "2", "--operation", operation, "--payload", JSON.generate(payload)) }
  record.call("evidence", { "id" => "evidence-1", "source" => "linear", "retrievedAt" => "2026-09-07T12:00:00Z", "contentHash" => "abc123", "freshnessState" => "fresh" })
  record.call("deviation", { "id" => "DEV-002", "findingSet" => "tiah-add-to-parked", "severity" => "blocker", "status" => "detected", "summary" => "Recovery gap", "owner" => "leads-service", "evidenceSnapshotId" => "evidence-1" })
  record.call("status", { "id" => "DEV-002", "findingSet" => "tiah-add-to-parked", "fromStatus" => "detected", "toStatus" => "resolving", "actorType" => "user", "actorId" => "tech-lead", "reason" => "Recovery work started", "changedAt" => "2026-09-07T12:30:00Z", "evidenceRefs" => ["evidence-1"] })
  record.call("approval", { "id" => "approval-1", "actionType" => "linear_comment", "target" => { "issue" => "DEV-002" }, "proposal" => { "body" => "Review recovery gap" }, "requestedBy" => "agent", "requestedAt" => "2026-09-07T12:31:00Z" })
  record.call("approval_transition", { "id" => "approval-1", "toStatus" => "approved", "actorType" => "user", "actorId" => "tech-lead", "reason" => "Evidence reviewed.", "decidedAt" => "2026-09-07T12:35:00Z" })
  record.call("approval_transition", { "id" => "approval-1", "toStatus" => "executed", "actorType" => "system", "actorId" => "planforge", "reason" => "External action result recorded.", "decidedAt" => "2026-09-07T12:36:00Z", "result" => { "automaticPosting" => false } })
  record.call("approval", { "id" => "approval-2", "actionType" => "linear_comment", "target" => { "issue" => "DEV-002" }, "proposal" => { "body" => "Review recovery gap" }, "requestedBy" => "agent", "requestedAt" => "2026-09-07T12:40:00Z" })
  expect_python_failure("non-human approval", STATE_RECORDER, "--database", database, "--plan-id", "parked-appraisal-signal-clarity", "--plan-version", "2", "--operation", "approval_transition", "--payload", JSON.generate({ "id" => "approval-2", "toStatus" => "approved", "actorType" => "agent", "actorId" => "planforge", "reason" => "Automated approval", "decidedAt" => "2026-09-07T12:41:00Z" }))
  expect_python_failure("invalid deviation transition", STATE_RECORDER, "--database", database, "--plan-id", "parked-appraisal-signal-clarity", "--plan-version", "2", "--operation", "status", "--payload", JSON.generate({ "id" => "DEV-002", "findingSet" => "tiah-add-to-parked", "fromStatus" => "resolving", "toStatus" => "detected", "actorType" => "user", "actorId" => "tech-lead", "reason" => "Invalid rewind", "changedAt" => "2026-09-07T12:42:00Z" }))
  expect_python_failure("invalid approval transition", STATE_RECORDER, "--database", database, "--plan-id", "parked-appraisal-signal-clarity", "--plan-version", "2", "--operation", "approval_transition", "--payload", JSON.generate({ "id" => "approval-1", "toStatus" => "approved", "actorType" => "user", "actorId" => "tech-lead", "reason" => "Repeat approval", "decidedAt" => "2026-09-07T12:37:00Z" }))
  record.call("audit", { "eventType" => "proposal_created", "actorType" => "agent", "actorId" => "planforge", "occurredAt" => "2026-09-07T12:31:00Z", "data" => { "approvalId" => "approval-1" } })

  dynamic_status = expect_python_success(DYNAMIC_SERVER, "--plan-dir", File.join(REPO_ROOT, "output", "parked-appraisal-signal-v2"), "--check")
  dynamic_payload = JSON.parse(dynamic_status)
  fail!("dynamic API omitted plan identity") unless dynamic_payload.dig("plan", "planId") == "parked-appraisal-signal-clarity"
  fail!("dynamic API omitted deviations") unless dynamic_payload["deviations"] >= 2
  fail!("dynamic API omitted endpoint checks") unless dynamic_payload.dig("endpointChecks", "project") == true
  fail!("dynamic API omitted blocker filtering") unless dynamic_payload.dig("endpointChecks", "filteredBlockers") >= 1
  fail!("dynamic API omitted sync state") unless dynamic_payload.dig("sync", "state") == "degraded"

  server_stdin, server_stdout, server_stderr, server_wait = Open3.popen3(
    "python3", DYNAMIC_SERVER, "--plan-dir", File.join(REPO_ROOT, "output", "parked-appraisal-signal-v2"),
    "--project-id", "3fd97447-9073-417b-8770-60ce81fe6d23", "--auth-token", "planforge-test-token", "--port", "0"
  )
  begin
    base_url = server_stdout.gets&.strip
    fail!("dynamic server did not start") unless base_url&.start_with?("http://")
    uri = URI.parse("#{base_url}/api/status")
    unauthorized = Net::HTTP.get_response(uri)
    fail!("dynamic API accepted an unauthorized request") unless unauthorized.code == "401"
    authorized_request = Net::HTTP::Get.new(uri)
    authorized_request["Authorization"] = "Bearer planforge-test-token"
    authorized = Net::HTTP.start(uri.hostname, uri.port, open_timeout: 2, read_timeout: 2) { |http| http.request(authorized_request) }
  fail!("dynamic API rejected an authorized request") unless authorized.code == "200"
    widget_uri = URI.parse("#{base_url}/parked-appraisal-signal-widget.html?live=1")
    widget_response = Net::HTTP.get_response(widget_uri)
    fail!("dynamic server did not serve the plan package widget") unless widget_response.code == "200" && widget_response.body.include?("liveRequested")
    detail_uri = URI.parse("#{base_url}/deviation-tiah-add-to-parked-dev-002.html?live=1")
    detail_response = Net::HTTP.get_response(detail_uri)
    fail!("dynamic server did not serve the generic deviation detail page") unless detail_response.code == "200" && detail_response.body.include?("DEV-002")
  ensure
    server_stdin.close unless server_stdin.closed?
    Process.kill("TERM", server_wait.pid) rescue nil
    server_wait.value
    server_stdout.close unless server_stdout.closed?
    server_stderr.close unless server_stderr.closed?
  end
end

puts "foundation smoke tests passed"
