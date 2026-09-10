#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "optparse"
require "yaml"

def fail!(message)
  warn "Linear evidence collection failed: #{message}"
  exit 1
end

def require_string!(value, label)
  fail!("#{label} must be a non-empty string") unless value.is_a?(String) && !value.strip.empty?
end

options = {}
OptionParser.new do |parser|
  parser.banner = "Usage: collect_linear_evidence.rb --plan PLAN.yaml --input LINEAR.json --output OUTPUT.json"
  parser.on("--plan PATH", "Frozen central execution-plan.yaml") { |value| options[:plan] = value }
  parser.on("--input PATH", "Read-only Linear snapshot JSON") { |value| options[:input] = value }
  parser.on("--output PATH", "Normalized Linear evidence JSON output") { |value| options[:output] = value }
end.parse!

%i[plan input output].each { |key| fail!("--#{key} is required") unless options[key] }

plan_path = File.expand_path(options.fetch(:plan))
input_path = File.expand_path(options.fetch(:input))
output_path = File.expand_path(options.fetch(:output))
fail!("plan not found at #{plan_path}") unless File.file?(plan_path)
fail!("Linear snapshot not found at #{input_path}") unless File.file?(input_path)

plan = YAML.safe_load(File.read(plan_path), permitted_classes: [], aliases: false)
fail!("plan must be a YAML object") unless plan.is_a?(Hash)
fail!("plan must be frozen") unless plan["status"] == "frozen"
canonical = plan["canonicalPlan"]
fail!("plan canonicalPlan must identify Linear") unless canonical.is_a?(Hash) && canonical["system"] == "linear"
require_string!(canonical["projectUrl"], "canonical projectUrl")
require_string!(canonical["projectId"], "canonical projectId")

snapshot = JSON.parse(File.read(input_path))
fail!("Linear snapshot must be a JSON object") unless snapshot.is_a?(Hash)
project = snapshot["project"] || {}
if project["id"] && project["id"] != canonical["projectId"]
  fail!("Linear project id does not match frozen plan")
end
if project["url"] && project["url"] != canonical["projectUrl"]
  fail!("Linear project URL does not match frozen plan")
end

issues = snapshot["issues"] || []
comments = snapshot["comments"] || []
documents = snapshot["documents"] || []
%w[issues comments documents].each do |key|
  fail!("Linear #{key} must be an array") unless snapshot[key].nil? || snapshot[key].is_a?(Array)
end

records = [
  {
    "kind" => "linear",
    "locator" => canonical["projectId"],
    "url" => canonical["projectUrl"],
    "title" => project["name"] || "Linear project"
  }
]
documents.each do |document|
  next unless document.is_a?(Hash) && document["id"]
  records << {
    "kind" => "linear",
    "locator" => document["id"],
    "url" => document["url"],
    "title" => document["title"] || "Linear document"
  }
end
issues.each do |issue|
  next unless issue.is_a?(Hash) && issue["id"]
  records << {
    "kind" => "linear",
    "locator" => issue["identifier"] || issue["id"],
    "url" => issue["url"],
    "title" => issue["title"] || "Linear issue"
  }
end
comments.each do |comment|
  next unless comment.is_a?(Hash) && comment["id"]
  records << {
    "kind" => "linear",
    "locator" => comment["id"],
    "url" => comment["url"],
    "title" => "Linear comment"
  }
end

payload = {
  "schemaVersion" => "1.0",
  "source" => "linear",
  "plan" => { "planId" => plan.fetch("planId"), "planVersion" => plan.fetch("planVersion") },
  "canonicalPlan" => canonical,
  "sourceArtifact" => input_path,
  "retrievedAt" => snapshot["retrievedAt"],
  "project" => project,
  "documents" => documents,
  "issues" => issues,
  "comments" => comments,
  "evidenceRecords" => records
}
File.write(output_path, JSON.pretty_generate(payload) + "\n")
puts "wrote Linear evidence: #{output_path}"
