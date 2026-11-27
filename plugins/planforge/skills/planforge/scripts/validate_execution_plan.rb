#!/usr/bin/env ruby
# frozen_string_literal: true

require "yaml"

REQUIRED_ROOT_KEYS = %w[schemaVersion planId planVersion status canonicalPlan feature repositories workflow acceptanceCriteria artifacts exceptions freeze].freeze

def fail!(message)
  warn "execution-plan validation failed: #{message}"
  exit 1
end

path = ARGV.fetch(0) { fail!("usage: validate_execution_plan.rb <execution-plan.yaml>") }
data = YAML.safe_load(File.read(path), permitted_classes: [], aliases: false)
fail!("root must be a mapping") unless data.is_a?(Hash)

missing = REQUIRED_ROOT_KEYS.reject { |key| data.key?(key) }
fail!("missing required keys: #{missing.join(', ')}") unless missing.empty?
fail!("planId must be a non-empty string") unless data["planId"].is_a?(String) && !data["planId"].strip.empty?
fail!("planVersion must be a positive integer") unless data["planVersion"].is_a?(Integer) && data["planVersion"] > 0
fail!("status must be frozen") unless data["status"] == "frozen"
fail!("repositories must be a list") unless data["repositories"].is_a?(Array)
fail!("repositories must not be empty") if data["repositories"].empty?
fail!("acceptanceCriteria must be a list") unless data["acceptanceCriteria"].is_a?(Array)
fail!("workflow.phases must be a non-empty list") unless data.dig("workflow", "phases").is_a?(Array) && !data.dig("workflow", "phases").empty?
fail!("exceptions must be a list") unless data["exceptions"].is_a?(Array)
fail!("freeze.decisionsImmutable must be true") unless data.dig("freeze", "decisionsImmutable") == true

repository_ids = data["repositories"].map do |repository|
  fail!("each repository must be a mapping") unless repository.is_a?(Hash)
  id = repository["id"] || repository["name"] || repository["repository"]
  fail!("each repository needs id or name") unless id.is_a?(String) && !id.strip.empty?
  id
end.compact
fail!("repository identifiers must be unique") unless repository_ids.uniq.length == repository_ids.length

criteria_ids = data["acceptanceCriteria"].map do |criterion|
  fail!("each acceptance criterion must be a mapping") unless criterion.is_a?(Hash)
  id = criterion["id"]
  fail!("each acceptance criterion needs an id") unless id.is_a?(String) && !id.strip.empty?
  fail!("acceptance criterion #{id} needs a verification method") unless criterion["verification"].is_a?(String) && !criterion["verification"].strip.empty?
  id
end.compact
fail!("acceptance-criteria identifiers must be unique") unless criteria_ids.uniq.length == criteria_ids.length

puts "valid execution plan: #{data['planId']} v#{data['planVersion']} (#{repository_ids.length} repositories, #{criteria_ids.length} acceptance criteria)"
