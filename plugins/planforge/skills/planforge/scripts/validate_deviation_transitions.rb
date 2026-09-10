#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "optparse"

def fail!(message)
  warn "deviation transition validation failed: #{message}"
  exit 1
end

options = {}
OptionParser.new do |parser|
  parser.banner = "Usage: validate_deviation_transitions.rb --previous ANALYSIS.json --current ANALYSIS.json [--model MODEL.json]"
  parser.on("--previous PATH", "Previous deviation analysis") { |value| options[:previous] = value }
  parser.on("--current PATH", "Current deviation analysis") { |value| options[:current] = value }
  parser.on("--model PATH", "Deviation status model") { |value| options[:model] = value }
end.parse!

%i[previous current].each { |key| fail!("--#{key} is required") unless options[key] }
model_path = options[:model] || File.expand_path("../references/deviation-status-model.json", __dir__)
previous = JSON.parse(File.read(File.expand_path(options.fetch(:previous))))
current = JSON.parse(File.read(File.expand_path(options.fetch(:current))))
model = JSON.parse(File.read(File.expand_path(model_path)))

previous_by_id = Array(previous["deviations"]).to_h { |deviation| [deviation.fetch("id"), deviation.fetch("status")] }
current_by_id = Array(current["deviations"]).to_h { |deviation| [deviation.fetch("id"), deviation.fetch("status")] }

current_by_id.each do |id, current_status|
  next unless previous_by_id.key?(id)
  previous_status = previous_by_id.fetch(id)
  next if previous_status == current_status
  allowed = Array(model.fetch("transitions").fetch(previous_status, []))
  fail!("#{id}: #{previous_status} -> #{current_status} is not an allowed transition") unless allowed.include?(current_status)
end

puts "valid deviation status transitions"
