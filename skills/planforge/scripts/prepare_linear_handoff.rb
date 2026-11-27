#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "fileutils"
require "optparse"

def fail!(message)
  warn "Linear handoff preparation failed: #{message}"
  exit 1
end

def portable_path(path)
  expanded = File.expand_path(path)
  working_directory = File.expand_path(Dir.pwd)
  return "." if expanded == working_directory

  prefix = "#{working_directory}#{File::SEPARATOR}"
  expanded.start_with?(prefix) ? expanded.delete_prefix(prefix) : File.basename(expanded)
end

options = {}
OptionParser.new do |parser|
  parser.banner = "Usage: prepare_linear_handoff.rb --analysis deviation-analysis.json --output-dir OUTPUT_DIR"
  parser.on("--analysis PATH", "Structured deviation-analysis.json") { |value| options[:analysis] = value }
  parser.on("--output-dir PATH", "Directory for linear-handoff.json") { |value| options[:output_dir] = value }
end.parse!

%i[analysis output_dir].each { |key| fail!("--#{key} is required") unless options[key] }

analysis_path = File.expand_path(options.fetch(:analysis))
output_dir = File.expand_path(options.fetch(:output_dir))
fail!("analysis not found at #{analysis_path}") unless File.file?(analysis_path)

analysis = JSON.parse(File.read(analysis_path))
fail!("analysis root must be a JSON object") unless analysis.is_a?(Hash)
plan = analysis["plan"]
canonical = plan && plan["canonicalPlan"]
fail!("analysis is missing plan identity") unless plan.is_a?(Hash) && plan["planId"].is_a?(String) && plan.key?("planVersion")
fail!("analysis canonical plan must be Linear") unless canonical.is_a?(Hash) && canonical["system"] == "linear"
fail!("analysis canonical plan is missing projectUrl") unless canonical["projectUrl"].is_a?(String) && !canonical["projectUrl"].empty?
comment = analysis["linearComment"]
fail!("analysis is missing the canonical comment body") unless comment.is_a?(Hash) && comment["body"].is_a?(String) && !comment["body"].empty?

deviations = analysis.fetch("deviations", [])
fail!("analysis deviations must be an array") unless deviations.is_a?(Array)
warnings = analysis.fetch("warnings", [])
fail!("analysis warnings must be an array") unless warnings.is_a?(Array)

FileUtils.mkdir_p(output_dir)
handoff = {
  "schemaVersion" => "1.0",
  "status" => "ready_for_user_review",
  "action" => "copy_comment_to_linear",
  "plan" => {
    "planId" => plan.fetch("planId"),
    "planVersion" => plan.fetch("planVersion")
  },
  "target" => {
    "system" => "linear",
    "projectId" => canonical["projectId"],
    "projectUrl" => canonical.fetch("projectUrl"),
    "documentId" => canonical["documentId"]
  },
  "comment" => {
    "body" => comment.fetch("body"),
    "sourceAnalysis" => portable_path(analysis_path)
  },
  "summary" => {
    "deviations" => deviations.length,
    "warnings" => warnings.length
  },
  "postPolicy" => {
    "automaticPosting" => false,
    "requiresExplicitUserAction" => true,
    "systemOfRecord" => "linear"
  }
}

output_path = File.join(output_dir, "linear-handoff.json")
File.write(output_path, JSON.pretty_generate(handoff) + "\n")
puts "wrote Linear handoff: #{output_path}"
