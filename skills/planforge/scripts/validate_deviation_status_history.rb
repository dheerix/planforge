#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "optparse"
require "time"

def fail!(message)
  warn "deviation status history validation failed: #{message}"
  exit 1
end

options = {}
OptionParser.new do |parser|
  parser.banner = "Usage: validate_deviation_status_history.rb --analysis ANALYSIS.json --history HISTORY.json"
  parser.on("--analysis PATH", "Current deviation analysis") { |value| options[:analysis] = value }
  parser.on("--history PATH", "Status history for one deviation") { |value| options[:history] = value }
  parser.on("--model PATH", "Deviation status model") { |value| options[:model] = value }
end.parse!

%i[analysis history].each { |key| fail!("--#{key} is required") unless options[key] }
analysis = JSON.parse(File.read(File.expand_path(options.fetch(:analysis))))
history = JSON.parse(File.read(File.expand_path(options.fetch(:history))))
model_path = options[:model] || File.expand_path("../references/deviation-status-model.json", __dir__)
model = JSON.parse(File.read(File.expand_path(model_path)))

fail!("history must be an object") unless history.is_a?(Hash)
fail!("history schemaVersion must be 1.0") unless history["schemaVersion"] == "1.0"
plan = history["plan"]
analysis_plan = analysis["plan"] || {}
fail!("history plan must contain planId and planVersion") unless plan.is_a?(Hash) && plan["planId"] && plan.key?("planVersion")
fail!("history plan identity does not match analysis") unless plan["planId"] == analysis_plan["planId"] && plan["planVersion"] == analysis_plan["planVersion"]
finding_id = history["findingId"]
fail!("findingId must be a non-empty string") unless finding_id.is_a?(String) && !finding_id.empty?
finding = Array(analysis["deviations"]).find { |item| item["id"] == finding_id }
fail!("finding #{finding_id} is not present in analysis") unless finding

statuses = Array(model["statuses"])
aliases = model["aliases"] || {}
normalize = ->(status) { aliases.fetch(status, status) }
initial = normalize.call(history["initialStatus"])
fail!("unsupported initial status #{history["initialStatus"]}") unless statuses.include?(initial)
events = history["events"]
fail!("events must be an array") unless events.is_a?(Array)
current = initial
events.each_with_index do |event, index|
  fail!("event #{index + 1} must be an object") unless event.is_a?(Hash)
  from = normalize.call(event["from"])
  to = normalize.call(event["to"])
  fail!("event #{index + 1} has invalid transition #{from} -> #{to}") unless from == current && statuses.include?(to) && Array(model.fetch("transitions").fetch(from, [])).include?(to)
  begin
    Time.iso8601(event.fetch("changedAt"))
  rescue KeyError, ArgumentError
    fail!("event #{index + 1} changedAt must be an ISO-8601 timestamp")
  end
  actor = event["actor"]
  fail!("event #{index + 1} actor must contain type and id") unless actor.is_a?(Hash) && actor["type"].is_a?(String) && actor["id"].is_a?(String) && !actor["type"].empty? && !actor["id"].empty?
  fail!("event #{index + 1} reason must be a non-empty string") unless event["reason"].is_a?(String) && !event["reason"].strip.empty?
  fail!("event #{index + 1} evidenceRefs must be an array") unless event["evidenceRefs"].is_a?(Array)
  current = to
end

fail!("history does not end at analysis status") unless current == normalize.call(finding["status"])
puts "valid deviation status history for #{finding_id}"
