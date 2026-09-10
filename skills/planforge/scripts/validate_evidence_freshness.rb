#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "optparse"
require "time"

def fail!(message)
  warn "evidence freshness validation failed: #{message}"
  exit 1
end

options = {}
OptionParser.new do |parser|
  parser.banner = "Usage: validate_evidence_freshness.rb --input COMPARISON.json --as-of ISO8601 --max-age-hours HOURS"
  parser.on("--input PATH", "Unified comparison input") { |value| options[:input] = value }
  parser.on("--as-of TIME", "Evaluation time in ISO-8601 format") { |value| options[:as_of] = value }
  parser.on("--max-age-hours HOURS", Float, "Maximum permitted source age") { |value| options[:max_age_hours] = value }
end.parse!

%i[input as_of max_age_hours].each { |key| fail!("--#{key.to_s.tr("_", "-")} is required") unless options[key] }
input = JSON.parse(File.read(File.expand_path(options.fetch(:input))))
fail!("comparison input must be an object") unless input.is_a?(Hash)
begin
  as_of = Time.iso8601(options.fetch(:as_of)).utc
rescue ArgumentError
  fail!("--as-of must be an ISO-8601 timestamp")
end
fail!("--max-age-hours must be positive") unless options.fetch(:max_age_hours).positive?

stale = []
Array(input["sources"]).each do |source|
  fail!("each source must contain id and retrievedAt") unless source.is_a?(Hash) && source["id"].is_a?(String) && source["retrievedAt"].is_a?(String)
  begin
    retrieved_at = Time.iso8601(source.fetch("retrievedAt")).utc
  rescue ArgumentError
    fail!("source #{source["id"]} retrievedAt must be ISO-8601")
  end
  age_hours = (as_of - retrieved_at) / 3600.0
  fail!("source #{source["id"]} was retrieved in the future") if age_hours.negative?
  stale << { "id" => source["id"], "retrievedAt" => source["retrievedAt"], "ageHours" => age_hours.round(3) } if age_hours > options.fetch(:max_age_hours)
end

unless stale.empty?
  fail!("stale evidence sources: #{stale.map { |source| "#{source["id"]} (#{source["ageHours"]}h)" }.join(", ")}")
end

puts JSON.pretty_generate("status" => "fresh", "asOf" => as_of.iso8601, "maxAgeHours" => options.fetch(:max_age_hours), "sources" => Array(input["sources"]).map { |source| { "id" => source["id"], "retrievedAt" => source["retrievedAt"] } })
