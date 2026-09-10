#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "optparse"
require "yaml"

def fail!(message)
  warn "comparison input build failed: #{message}"
  exit 1
end

def read_json(path)
  JSON.parse(File.read(path))
rescue JSON::ParserError => e
  fail!("invalid JSON in #{path}: #{e.message}")
end

def read_source(path, expected_plan_id, expected_version)
  value = read_json(path)
  fail!("source #{path} must be a JSON object") unless value.is_a?(Hash)
  plan = value["plan"] || {}
  fail!("source #{path} has the wrong plan identity") unless plan["planId"] == expected_plan_id && plan["planVersion"] == expected_version
  value
end

options = {}
OptionParser.new do |parser|
  parser.banner = "Usage: build_comparison_input.rb --plan PLAN.yaml --checks CHECKS.json --output OUTPUT.json [--linear PATH] [--repository PATH] [--pull-request PATH]"
  parser.on("--plan PATH", "Frozen central execution-plan.yaml") { |value| options[:plan] = value }
  parser.on("--checks PATH", "Comparison checks JSON") { |value| options[:checks] = value }
  parser.on("--output PATH", "Unified comparison-input JSON output") { |value| options[:output] = value }
  parser.on("--linear PATH", "Normalized Linear evidence JSON") { |value| options[:linear] = value }
  parser.on("--repository PATH", "Normalized repository evidence JSON") { |value| options[:repository] = value }
  parser.on("--pull-request PATH", "Normalized pull-request evidence JSON") { |value| options[:pull_request] = value }
end.parse!

%i[plan checks output].each { |key| fail!("--#{key} is required") unless options[key] }
plan_path = File.expand_path(options.fetch(:plan))
checks_path = File.expand_path(options.fetch(:checks))
output_path = File.expand_path(options.fetch(:output))
fail!("plan not found at #{plan_path}") unless File.file?(plan_path)
fail!("checks not found at #{checks_path}") unless File.file?(checks_path)

plan = YAML.safe_load(File.read(plan_path), permitted_classes: [], aliases: false)
fail!("plan must be a YAML object") unless plan.is_a?(Hash)
fail!("plan must be frozen") unless plan["status"] == "frozen"
plan_id = plan.fetch("planId")
plan_version = plan.fetch("planVersion")
checks = read_json(checks_path)
fail!("checks root must be a JSON object") unless checks.is_a?(Hash) && checks["checks"].is_a?(Array)

source_paths = {
  "linear" => options[:linear],
  "repository" => options[:repository],
  "pull_request" => options[:pull_request]
}.compact
sources = source_paths.map do |source_id, path|
  value = read_source(File.expand_path(path), plan_id, plan_version)
  {
    "id" => source_id,
    "source" => value["source"],
    "sourceArtifact" => value["sourceArtifact"],
    "evidenceRecords" => value["evidenceRecords"] || [],
    "retrievedAt" => value["retrievedAt"]
  }
end
source_ids = sources.map { |source| source["id"] }

checks.fetch("checks").each_with_index do |check, index|
  next unless check.is_a?(Hash)
  Array(check["sourceIds"]).each do |source_id|
    fail!("check #{index + 1} references unknown source #{source_id}") unless source_ids.include?(source_id)
  end
end

payload = {
  "schemaVersion" => "1.0",
  "plan" => { "planId" => plan_id, "planVersion" => plan_version },
  "sourcePlan" => plan_path,
  "sources" => sources,
  "checks" => checks.fetch("checks")
}
File.write(output_path, JSON.pretty_generate(payload) + "\n")
puts "wrote unified comparison input: #{output_path}"
