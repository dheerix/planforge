#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "open3"
require "optparse"
require "yaml"

def fail!(message)
  warn "repository evidence collection failed: #{message}"
  exit 1
end

def run_git(path, *arguments)
  stdout, stderr, status = Open3.capture3("git", "-C", path, *arguments)
  return { "ok" => true, "value" => stdout.strip } if status.success?

  { "ok" => false, "error" => (stderr.strip.empty? ? "git exited with #{status.exitstatus}" : stderr.strip) }
end

options = {}
OptionParser.new do |parser|
  parser.banner = "Usage: collect_repository_evidence.rb --plan PLAN.yaml --workspace-root PATH --output OUTPUT.json"
  parser.on("--plan PATH", "Frozen central execution-plan.yaml") { |value| options[:plan] = value }
  parser.on("--workspace-root PATH", "Workspace root containing plan repositories") { |value| options[:workspace_root] = value }
  parser.on("--output PATH", "Repository evidence JSON output") { |value| options[:output] = value }
end.parse!

%i[plan workspace_root output].each { |key| fail!("--#{key} is required") unless options[key] }

plan_path = File.expand_path(options.fetch(:plan))
workspace_root = File.expand_path(options.fetch(:workspace_root))
output_path = File.expand_path(options.fetch(:output))
fail!("plan not found at #{plan_path}") unless File.file?(plan_path)
plan = YAML.safe_load(File.read(plan_path), permitted_classes: [], aliases: false)
fail!("plan must be a YAML object") unless plan.is_a?(Hash)
fail!("plan must be frozen") unless plan["status"] == "frozen"
fail!("planId and planVersion are required") unless plan["planId"].is_a?(String) && plan.key?("planVersion")
repositories = plan["repositories"]
fail!("plan repositories must be an array") unless repositories.is_a?(Array)

snapshots = repositories.map do |repository|
  repository_id = repository["id"] || repository["name"]
  relative_path = repository["path"]
  fail!("repository is missing id/name") unless repository_id.is_a?(String) && !repository_id.empty?
  fail!("repository #{repository_id} is missing path") unless relative_path.is_a?(String) && !relative_path.empty?
  repository_path = File.expand_path(relative_path, workspace_root)
  snapshot = {
    "id" => repository_id,
    "path" => relative_path,
    "absolutePath" => repository_path,
    "available" => Dir.exist?(repository_path),
    "evidenceRecords" => [
      {
        "kind" => "repository",
        "locator" => relative_path,
        "repository" => repository_id,
        "path" => relative_path
      }
    ]
  }
  unless snapshot["available"]
    snapshot["unavailableReason"] = "repository directory not found"
    next snapshot
  end

  branch = run_git(repository_path, "branch", "--show-current")
  commit = run_git(repository_path, "rev-parse", "HEAD")
  status = run_git(repository_path, "status", "--short")
  latest_commit_at = run_git(repository_path, "log", "-1", "--format=%cI")
  snapshot["git"] = {
    "branch" => branch["ok"] ? branch["value"] : nil,
    "commit" => commit["ok"] ? commit["value"] : nil,
    "workingTreeChanges" => status["ok"] ? status["value"].lines.map(&:strip).reject(&:empty?) : [],
    "latestCommitAt" => latest_commit_at["ok"] ? latest_commit_at["value"] : nil,
    "errors" => [branch, commit, status, latest_commit_at].reject { |result| result["ok"] }.map { |result| result["error"] }
  }
  snapshot
end

payload = {
  "schemaVersion" => "1.0",
  "source" => "repository",
  "plan" => { "planId" => plan.fetch("planId"), "planVersion" => plan.fetch("planVersion") },
  "sourceArtifact" => plan_path,
  "workspaceRoot" => workspace_root,
  "repositories" => snapshots
}

File.write(output_path, JSON.pretty_generate(payload) + "\n")
puts "wrote repository evidence: #{output_path}"
