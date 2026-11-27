#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "fileutils"
require "open3"
require "optparse"
require "rbconfig"
require "tmpdir"
require "yaml"

SCRIPT_DIR = File.expand_path(__dir__)
ANALYZER = File.join(SCRIPT_DIR, "analyze_deviations.rb")

def fail!(message)
  warn "plan/evidence comparison failed: #{message}"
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
  fail!("#{path} must contain a JSON object") unless value.is_a?(Hash)
  value
rescue JSON::ParserError => e
  fail!("invalid JSON in #{path}: #{e.message}")
end

def read_plan(path)
  value = YAML.safe_load(File.read(path), permitted_classes: [], aliases: false)
  fail!("#{path} must contain a YAML object") unless value.is_a?(Hash)
  fail!("plan status must be frozen") unless value["status"] == "frozen"
  fail!("planId must be a non-empty string") unless value["planId"].is_a?(String) && !value["planId"].empty?
  fail!("planVersion must be present") unless value.key?("planVersion")
  value
rescue Psych::Exception => e
  fail!("invalid YAML in #{path}: #{e.message}")
end

def require_string!(value, label)
  fail!("#{label} must be a non-empty string") unless value.is_a?(String) && !value.strip.empty?
end

options = {}
OptionParser.new do |parser|
  parser.banner = "Usage: compare_plan_evidence.rb --plan PLAN.yaml --evidence CHECKS.json --output-dir OUTPUT_DIR [--rules RULES.json]"
  parser.on("--plan PATH", "Frozen central execution-plan.yaml") { |value| options[:plan] = value }
  parser.on("--evidence PATH", "Comparison checks JSON") { |value| options[:evidence] = value }
  parser.on("--output-dir PATH", "Directory for comparison-evidence.json and deviation outputs") { |value| options[:output_dir] = value }
  parser.on("--rules PATH", "Data-driven deviation rule registry") { |value| options[:rules] = value }
end.parse!

%i[plan evidence output_dir].each { |key| fail!("--#{key} is required") unless options[key] }

plan_path = File.expand_path(options.fetch(:plan))
evidence_path = File.expand_path(options.fetch(:evidence))
output_dir = File.expand_path(options.fetch(:output_dir))
fail!("frozen plan not found at #{plan_path}") unless File.file?(plan_path)
fail!("comparison evidence not found at #{evidence_path}") unless File.file?(evidence_path)
plan = read_plan(plan_path)
input = read_json(evidence_path)
rules_path = File.expand_path(options[:rules] || File.join(SCRIPT_DIR, "..", "references", "deviation-rules.json"))
fail!("deviation rules not found at #{rules_path}") unless File.file?(rules_path)
rules = read_json(rules_path).fetch("rules")
fail!("deviation rules must contain a rules object") unless rules.is_a?(Hash)
checks = input["checks"]
fail!("comparison evidence must contain a checks array") unless checks.is_a?(Array)
sources = Array(input["sources"])
source_by_id = sources.to_h { |source| [source["id"], source] if source.is_a?(Hash) && source["id"] }

checks.each_with_index do |check, index|
  fail!("check #{index + 1} must be an object") unless check.is_a?(Hash)
  require_string!(check["id"], "check #{index + 1} id")
  require_string!(check["category"], "check #{index + 1} category")
  fail!("check #{index + 1} planVersion must be present") if check.key?("planVersion") && check["planVersion"].nil?
  fail!("check #{index + 1} result must be match or deviation") unless %w[match deviation].include?(check["result"])
  if check["result"] == "deviation"
    %w[summary owner expected actual recommendation status].each do |field|
      require_string!(check[field], "check #{index + 1} #{field}")
    end
    fail!("check #{index + 1} must contain evidenceLinks") unless check["evidenceLinks"].is_a?(Array) && !check["evidenceLinks"].empty?
    Array(check["sourceIds"]).each do |source_id|
      fail!("check #{index + 1} references unknown source #{source_id}") unless source_by_id.key?(source_id)
      source_records = Array(source_by_id.fetch(source_id)["evidenceRecords"])
      check["evidenceRecords"] = (Array(check["evidenceRecords"]) + source_records).uniq
      linked_records = source_records.select { |record| record.is_a?(Hash) && record["url"].is_a?(String) }
      check["evidenceLinks"] = (check["evidenceLinks"] + linked_records.map { |record| { "label" => record["title"] || record["locator"], "url" => record["url"] } }).uniq
    end
  end
end

FileUtils.mkdir_p(output_dir)
deviations = checks.select { |check| check["result"] == "deviation" }.map do |check|
  default_severity = rules.dig(check.fetch("category"), "defaultSeverity") || "medium"
  check.reject { |key, _| key == "result" }.merge(
    "planId" => check.fetch("planId", plan.fetch("planId")),
    "planVersion" => check.fetch("planVersion", plan.fetch("planVersion")),
    "severity" => check.fetch("severity", default_severity)
  )
end
normalized_evidence = File.join(output_dir, "comparison-evidence.json")
File.write(normalized_evidence, JSON.pretty_generate(deviations) + "\n")

arguments = [RbConfig.ruby, ANALYZER, "--plan", plan_path, "--evidence", normalized_evidence, "--output-dir", output_dir, "--allow-empty-evidence"]
arguments.concat(["--rules", rules_path])
stdout, stderr, status = Open3.capture3(*arguments)
warn stderr unless stderr.empty?
fail!(stdout.empty? ? "analyze_deviations.rb exited with #{status.exitstatus}" : stdout.strip) unless status.success?
puts stdout unless stdout.empty?

analysis_path = File.join(output_dir, "deviation-analysis.json")
analysis = JSON.parse(File.read(analysis_path))
analysis["comparison"] = {
  "schemaVersion" => "1.0",
  "sourceEvidence" => portable_path(evidence_path),
  "checks" => checks.length,
  "matched" => checks.count { |check| check["result"] == "match" },
  "deviations" => deviations.length
}
File.write(analysis_path, JSON.pretty_generate(analysis) + "\n")
puts "compared #{checks.length} checks: #{deviations.length} deviations"
