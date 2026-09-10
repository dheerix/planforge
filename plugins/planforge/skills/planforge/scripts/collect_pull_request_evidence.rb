#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "optparse"
require "yaml"

def fail!(message)
  warn "pull-request evidence collection failed: #{message}"
  exit 1
end

def require_string!(value, label)
  fail!("#{label} must be a non-empty string") unless value.is_a?(String) && !value.strip.empty?
end

options = {}
OptionParser.new do |parser|
  parser.banner = "Usage: collect_pull_request_evidence.rb --plan PLAN.yaml --input PRS.json --output OUTPUT.json"
  parser.on("--plan PATH", "Frozen central execution-plan.yaml") { |value| options[:plan] = value }
  parser.on("--input PATH", "Read-only pull-request snapshot JSON") { |value| options[:input] = value }
  parser.on("--output PATH", "Normalized pull-request evidence JSON output") { |value| options[:output] = value }
end.parse!

%i[plan input output].each { |key| fail!("--#{key} is required") unless options[key] }

plan_path = File.expand_path(options.fetch(:plan))
input_path = File.expand_path(options.fetch(:input))
output_path = File.expand_path(options.fetch(:output))
fail!("plan not found at #{plan_path}") unless File.file?(plan_path)
fail!("pull-request snapshot not found at #{input_path}") unless File.file?(input_path)

plan = YAML.safe_load(File.read(plan_path), permitted_classes: [], aliases: false)
fail!("plan must be a YAML object") unless plan.is_a?(Hash)
fail!("plan must be frozen") unless plan["status"] == "frozen"
repositories = plan["repositories"]
fail!("plan repositories must be an array") unless repositories.is_a?(Array)

linked = {}
repositories.each do |repository|
  repository_id = repository["id"] || repository["name"]
  Array(repository["pullRequests"]).each { |url| linked[url] = repository_id }
end

snapshot = JSON.parse(File.read(input_path))
fail!("pull-request snapshot must be a JSON object") unless snapshot.is_a?(Hash)
pull_requests = snapshot["pullRequests"]
fail!("pullRequests must be an array") unless pull_requests.is_a?(Array)

records = []
pull_requests.each_with_index do |pull_request, index|
  fail!("pull request #{index + 1} must be an object") unless pull_request.is_a?(Hash)
  url = pull_request["url"]
  require_string!(url, "pull request #{index + 1} url")
  fail!("pull request #{index + 1} is not linked from the frozen plan") unless linked.key?(url)
  repository_id = pull_request["repository"] || linked.fetch(url)
  fail!("pull request #{index + 1} repository does not match frozen plan") unless linked.fetch(url) == repository_id
  records << {
    "kind" => "pull_request",
    "locator" => pull_request["number"] || url,
    "url" => url,
    "repository" => repository_id,
    "title" => pull_request["title"] || "Pull request"
  }
end

payload = {
  "schemaVersion" => "1.0",
  "source" => "pull_request",
  "plan" => { "planId" => plan.fetch("planId"), "planVersion" => plan.fetch("planVersion") },
  "sourceArtifact" => input_path,
  "retrievedAt" => snapshot["retrievedAt"],
  "pullRequests" => pull_requests,
  "evidenceRecords" => records
}
File.write(output_path, JSON.pretty_generate(payload) + "\n")
puts "wrote pull-request evidence: #{output_path}"
