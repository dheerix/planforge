#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "fileutils"
require "optparse"
require "yaml"

def fail!(message)
  warn "deviation analysis failed: #{message}"
  exit 1
end

def portable_path(path)
  expanded = File.expand_path(path)
  working_directory = File.expand_path(Dir.pwd)
  return "." if expanded == working_directory

  prefix = "#{working_directory}#{File::SEPARATOR}"
  expanded.start_with?(prefix) ? expanded.delete_prefix(prefix) : File.basename(expanded)
end

def read_json(path)
  value = JSON.parse(File.read(path))
  fail!("#{path} must contain a JSON object or array") unless value.is_a?(Hash) || value.is_a?(Array)
  value
rescue JSON::ParserError => e
  fail!("invalid JSON in #{path}: #{e.message}")
end

def read_yaml(path)
  value = YAML.safe_load(File.read(path), permitted_classes: [], aliases: false)
  fail!("#{path} must contain a YAML object") unless value.is_a?(Hash)
  value
rescue Psych::Exception => e
  fail!("invalid YAML in #{path}: #{e.message}")
end

def read_rules(path)
  value = JSON.parse(File.read(path))
  fail!("rules root must be a JSON object") unless value.is_a?(Hash)
  rules = value["rules"]
  fail!("rules must contain a non-empty rules object") unless rules.is_a?(Hash) && !rules.empty?
  rules.each do |category, rule|
    valid_rule = rule.is_a?(Hash) && rule["description"].is_a?(String) && rule["requiredEvidence"].is_a?(Array)
    fail!("rule #{category} must define description and requiredEvidence") unless valid_rule
  end
  value
rescue JSON::ParserError => e
  fail!("invalid JSON in #{path}: #{e.message}")
end

def read_status_model(path)
  value = JSON.parse(File.read(path))
  statuses = value["statuses"]
  aliases = value["aliases"]
  fail!("status model must contain statuses and aliases") unless statuses.is_a?(Array) && aliases.is_a?(Hash)
  fail!("status model must define at least one status") if statuses.empty?
  value
rescue JSON::ParserError => e
  fail!("invalid JSON in #{path}: #{e.message}")
end

def require_string!(value, label)
  fail!("#{label} must be a non-empty string") unless value.is_a?(String) && !value.strip.empty?
  value
end

def evidence_entries(value, rules, status_model, allow_empty)
  entries = value.is_a?(Array) ? value : [value]
  fail!("evidence must contain at least one deviation") if entries.empty? && !allow_empty
  entries.each_with_index do |entry, index|
    fail!("evidence item #{index + 1} must be an object") unless entry.is_a?(Hash)
    require_string!(entry["id"], "evidence item #{index + 1} id")
    require_string!(entry["planId"], "evidence item #{index + 1} planId")
    fail!("evidence item #{index + 1} planVersion must be present") unless entry.key?("planVersion")
    require_string!(entry["category"], "evidence item #{index + 1} category")
    require_string!(entry["severity"], "evidence item #{index + 1} severity")
    require_string!(entry["status"], "evidence item #{index + 1} status")
    original_status = entry["status"]
    normalized_status = status_model.fetch("aliases", {}).fetch(original_status, original_status)
    fail!("evidence item #{index + 1} uses unsupported status #{original_status}") unless status_model.fetch("statuses").include?(normalized_status)
    entry["originalStatus"] = original_status if normalized_status != original_status
    entry["status"] = normalized_status
    require_string!(entry["summary"], "evidence item #{index + 1} summary")
    require_string!(entry["owner"], "evidence item #{index + 1} owner")
    require_string!(entry["expected"], "evidence item #{index + 1} expected")
    require_string!(entry["actual"], "evidence item #{index + 1} actual")
    require_string!(entry["recommendation"], "evidence item #{index + 1} recommendation")
    rule = rules[entry["category"]]
    fail!("evidence item #{index + 1} uses unsupported category #{entry["category"]}") unless rule
    rule.fetch("requiredEvidence", []).each do |field|
      fail!("evidence item #{index + 1} is missing rule-required field #{field}") unless entry.key?(field)
    end
    links = entry["evidenceLinks"]
    fail!("evidence item #{index + 1} evidenceLinks must be a non-empty array") unless links.is_a?(Array) && !links.empty?
    links.each_with_index do |link, link_index|
      valid_link = link.is_a?(Hash) && link["label"].is_a?(String) && link["url"].is_a?(String)
      fail!("evidence item #{index + 1} link #{link_index + 1} must contain label and url") unless valid_link
    end
    records = entry["evidenceRecords"] || []
    fail!("evidence item #{index + 1} evidenceRecords must be an array") unless records.is_a?(Array)
    records.each_with_index do |record, record_index|
      valid_record = record.is_a?(Hash) && record["kind"].is_a?(String) && record["locator"].is_a?(String)
      fail!("evidence item #{index + 1} record #{record_index + 1} must contain kind and locator") unless valid_record
      allowed_kinds = %w[linear pull_request repository local]
      fail!("evidence item #{index + 1} record #{record_index + 1} has unsupported kind #{record["kind"]}") unless allowed_kinds.include?(record["kind"])
    end
    sources = entry["evidenceSources"] || []
    fail!("evidence item #{index + 1} evidenceSources must be an array") unless sources.is_a?(Array)
    sources.each_with_index do |source, source_index|
      fail!("evidence item #{index + 1} source #{source_index + 1} must be a non-empty string") unless source.is_a?(String) && !source.strip.empty?
    end
  end
  entries
end

def linear_comment(plan, deviations, warnings)
  lines = [
    "## PlanForge deviation analysis",
    "",
    "Plan: #{plan.fetch("planId")} v#{plan.fetch("planVersion")}",
    "Canonical plan: #{plan.dig("canonicalPlan", "projectUrl") || "Linear project reference unavailable"}",
    "",
    "PlanForge compared the frozen execution plan with the linked implementation evidence below. Linear remains the system of record; this comment is the canonical review output for these findings.",
    ""
  ]
  unless warnings.empty?
    lines.concat(["**Provenance warning**", "", *warnings.map { |warning| "- #{warning}" }, ""])
  end

  deviations.each do |deviation|
    lines.concat([
      "### #{deviation.fetch("id")} — #{deviation.fetch("summary")}",
      "",
      "- Category: #{deviation.fetch("category")}",
      "- Severity: #{deviation.fetch("severity")}",
      "- Status: #{deviation.fetch("status")}",
      "- Owner: #{deviation.fetch("owner")}",
      "",
      "**Expected**",
      "",
      deviation.fetch("expected"),
      "",
      "**Actual evidence**",
      "",
      deviation.fetch("actual"),
      "",
      "**Impact**",
      "",
      *Array(deviation.fetch("impact", [])).map { |item| "- #{item}" },
      "",
      "**Recommended action**",
      "",
      deviation.fetch("recommendation"),
      "",
      "**Evidence**",
      "",
      *deviation.fetch("evidenceLinks").map { |link| "- [#{link.fetch("label")}](#{link.fetch("url")})" },
      ""
    ])
  end

  lines.join("\n")
end

options = {}
OptionParser.new do |parser|
  parser.banner = "Usage: analyze_deviations.rb --plan PLAN.yaml --evidence EVIDENCE.json --output-dir OUTPUT_DIR [--rules RULES.json]"
  parser.on("--plan PATH", "Frozen central execution-plan.yaml") { |value| options[:plan] = value }
  parser.on("--evidence PATH", "Structured linked PR/repository evidence JSON") { |value| options[:evidence] = value }
  parser.on("--output-dir PATH", "Directory for deviation-analysis.json and linear-comment.md") { |value| options[:output_dir] = value }
  parser.on("--rules PATH", "Data-driven deviation rule registry; defaults to references/deviation-rules.json") { |value| options[:rules] = value }
  parser.on("--allow-empty-evidence", "Allow a valid analysis with zero deviations") { options[:allow_empty] = true }
  parser.on("--status-model PATH", "Deviation status model; defaults to references/deviation-status-model.json") { |value| options[:status_model] = value }
end.parse!

%i[plan evidence output_dir].each { |key| fail!("--#{key.to_s.tr("_", "-")} is required") unless options[key] }

plan_path = File.expand_path(options.fetch(:plan))
evidence_path = File.expand_path(options.fetch(:evidence))
output_dir = File.expand_path(options.fetch(:output_dir))
rules_path = File.expand_path(options[:rules] || File.join(__dir__, "..", "references", "deviation-rules.json"))
status_model_path = File.expand_path(options[:status_model] || File.join(__dir__, "..", "references", "deviation-status-model.json"))
fail!("frozen plan not found at #{plan_path}") unless File.file?(plan_path)
fail!("evidence not found at #{evidence_path}") unless File.file?(evidence_path)
fail!("deviation rules not found at #{rules_path}") unless File.file?(rules_path)
fail!("deviation status model not found at #{status_model_path}") unless File.file?(status_model_path)

plan = read_yaml(plan_path)
fail!("plan status must be frozen") unless plan["status"] == "frozen"
require_string!(plan["planId"], "planId")
fail!("planVersion must be present") unless plan.key?("planVersion")
canonical_plan = plan["canonicalPlan"]
fail!("canonicalPlan.system must be linear") unless canonical_plan.is_a?(Hash) && canonical_plan["system"] == "linear"

rule_set = read_rules(rules_path)
status_model = read_status_model(status_model_path)
deviations = evidence_entries(read_json(evidence_path), rule_set.fetch("rules"), status_model, options[:allow_empty]).map do |deviation|
  deviation.merge("rule" => rule_set.fetch("rules").fetch(deviation.fetch("category")))
end
evidence_plan_ids = deviations.map { |deviation| deviation["planId"] }.uniq
evidence_plan_versions = deviations.map { |deviation| deviation["planVersion"] }.uniq
warnings = []
evidence_plan_ids.reject { |plan_id| plan_id == plan.fetch("planId") }.each do |plan_id|
  warnings << "Evidence item(s) reference related plan #{plan_id}, not the frozen plan #{plan.fetch("planId")}; confirm the Linear relationship before posting."
end
evidence_plan_versions.reject { |version| version == plan.fetch("planVersion") }.each do |version|
  warnings << "Evidence item(s) reference plan version #{version}, not the frozen plan version #{plan.fetch("planVersion")}; refresh evidence before posting."
end
FileUtils.mkdir_p(output_dir)

comment = linear_comment(plan, deviations, warnings)
analysis = {
  "schemaVersion" => "1.0",
  "plan" => {
    "planId" => plan.fetch("planId"),
    "planVersion" => plan.fetch("planVersion"),
    "canonicalPlan" => canonical_plan
  },
  "sourceArtifacts" => {
    "frozenPlan" => portable_path(plan_path),
    "linkedEvidence" => portable_path(evidence_path),
    "rules" => portable_path(rules_path),
    "statusModel" => portable_path(status_model_path)
  },
  "ruleSet" => {
    "schemaVersion" => rule_set["schemaVersion"],
    "categories" => rule_set.fetch("rules").keys
  },
  "statusModel" => {
    "schemaVersion" => status_model["schemaVersion"],
    "statuses" => status_model["statuses"],
    "aliases" => status_model["aliases"]
  },
  "evidencePlanIds" => evidence_plan_ids,
  "warnings" => warnings,
  "deviations" => deviations,
  "linearComment" => {
    "path" => portable_path(File.join(output_dir, "linear-comment.md")),
    "body" => comment
  }
}

File.write(File.join(output_dir, "deviation-analysis.json"), JSON.pretty_generate(analysis) + "\n")
File.write(File.join(output_dir, "linear-comment.md"), comment)
puts "wrote deviation analysis: #{output_dir}"
