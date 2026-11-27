#!/usr/bin/env ruby
# frozen_string_literal: true

require "digest"
require "json"
require "fileutils"
require "open3"
require "optparse"
require "rbconfig"
require "yaml"

SCRIPT_DIR = File.expand_path(__dir__)
COMPARATOR = File.join(SCRIPT_DIR, "compare_plan_evidence.rb")
HANDOFF = File.join(SCRIPT_DIR, "prepare_linear_handoff.rb")

def fail!(message)
  warn "deviation regeneration failed: #{message}"
  exit 1
end

def portable_path(path)
  expanded = File.expand_path(path)
  working_directory = File.expand_path(Dir.pwd)
  return "." if expanded == working_directory

  prefix = "#{working_directory}#{File::SEPARATOR}"
  expanded.start_with?(prefix) ? expanded.delete_prefix(prefix) : File.basename(expanded)
end

def sha256(path)
  Digest::SHA256.file(path).hexdigest
end

def frozen_plan(path)
  value = YAML.safe_load(File.read(path), permitted_classes: [], aliases: false)
  fail!("plan must be a YAML object") unless value.is_a?(Hash)
  fail!("plan status must be frozen") unless value["status"] == "frozen"
  fail!("planId must be present") unless value["planId"].is_a?(String) && !value["planId"].empty?
  fail!("planVersion must be present") unless value.key?("planVersion")
  value
rescue Psych::Exception => e
  fail!("invalid plan YAML: #{e.message}")
end

def run_script(script, *arguments)
  stdout, stderr, status = Open3.capture3(RbConfig.ruby, script, *arguments)
  warn stderr unless stderr.empty?
  fail!(stdout.empty? ? "#{File.basename(script)} exited with #{status.exitstatus}" : stdout.strip) unless status.success?
  puts stdout unless stdout.empty?
end

options = {}
OptionParser.new do |parser|
  parser.banner = "Usage: regenerate_deviation_analysis.rb --plan PLAN.yaml --evidence CHECKS.json --output-dir OUTPUT_DIR [--rules RULES.json]"
  parser.on("--plan PATH", "Frozen central execution-plan.yaml") { |value| options[:plan] = value }
  parser.on("--evidence PATH", "Comparison checks JSON") { |value| options[:evidence] = value }
  parser.on("--output-dir PATH", "New output directory; existing analysis is never overwritten") { |value| options[:output_dir] = value }
  parser.on("--rules PATH", "Data-driven deviation rule registry") { |value| options[:rules] = value }
end.parse!

%i[plan evidence output_dir].each { |key| fail!("--#{key} is required") unless options[key] }

plan_path = File.expand_path(options.fetch(:plan))
evidence_path = File.expand_path(options.fetch(:evidence))
output_dir = File.expand_path(options.fetch(:output_dir))
rules_path = File.expand_path(options[:rules] || File.join(SCRIPT_DIR, "..", "references", "deviation-rules.json"))
fail!("plan not found at #{plan_path}") unless File.file?(plan_path)
fail!("evidence not found at #{evidence_path}") unless File.file?(evidence_path)
fail!("rules not found at #{rules_path}") unless File.file?(rules_path)
plan = frozen_plan(plan_path)

if Dir.exist?(output_dir) && !Dir.empty?(output_dir)
  fail!("output directory is not empty; choose a new directory to preserve prior analysis")
end
FileUtils.mkdir_p(output_dir)

run_script(COMPARATOR, "--plan", plan_path, "--evidence", evidence_path, "--output-dir", output_dir, "--rules", rules_path)
run_script(HANDOFF, "--analysis", File.join(output_dir, "deviation-analysis.json"), "--output-dir", output_dir)

manifest = {
  "schemaVersion" => "1.0",
  "plan" => {
    "planId" => plan.fetch("planId"),
    "planVersion" => plan.fetch("planVersion")
  },
  "inputs" => {
    "plan" => { "path" => portable_path(plan_path), "sha256" => sha256(plan_path) },
    "evidence" => { "path" => portable_path(evidence_path), "sha256" => sha256(evidence_path) },
    "rules" => { "path" => portable_path(rules_path), "sha256" => sha256(rules_path) }
  },
  "outputs" => [
    "comparison-evidence.json",
    "deviation-analysis.json",
    "linear-comment.md",
    "linear-handoff.json"
  ],
  "regenerationPolicy" => {
    "preservePriorOutputs" => true,
    "overwriteExistingAnalysis" => false,
    "linearPosting" => "explicit_user_action_only"
  }
}
File.write(File.join(output_dir, "regeneration-manifest.json"), JSON.pretty_generate(manifest) + "\n")
puts "regenerated deviation analysis: #{plan.fetch("planId")} v#{plan.fetch("planVersion")}"
