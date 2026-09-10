#!/usr/bin/env ruby
# frozen_string_literal: true

require "optparse"
require "yaml"

def fail!(message)
  warn "execution-plan set validation failed: #{message}"
  exit 1
end

options = {}
OptionParser.new do |parser|
  parser.banner = "Usage: validate_execution_plan_set.rb --central CENTRAL.yaml --projections DIR"
  parser.on("--central PATH", "Central execution plan") { |value| options[:central] = value }
  parser.on("--projections PATH", "Directory containing repository projections") { |value| options[:projections] = value }
end.parse!

fail!("--central is required") unless options[:central]
fail!("--projections is required") unless options[:projections]

def read_plan(path)
  value = YAML.safe_load(File.read(path), permitted_classes: [], aliases: false)
  fail!("#{path} must contain a mapping") unless value.is_a?(Hash)
  value
end

central = read_plan(options[:central])
projection_paths = Dir.glob(File.join(options[:projections], "**", "execution-plan.yaml")).sort
fail!("no repository projections found") if projection_paths.empty?

%w[planId planVersion repositories acceptanceCriteria crossRepositoryDependencies].each do |key|
  fail!("central plan is missing #{key}") unless central.key?(key)
end

repositories = central["repositories"]
fail!("central repositories must be a non-empty list") unless repositories.is_a?(Array) && !repositories.empty?
repository_ids = repositories.map do |repository|
  fail!("central repository entries must be mappings") unless repository.is_a?(Hash)
  id = repository["id"] || repository["name"] || repository["repository"]
  fail!("central repository entry needs id or name") unless id.is_a?(String) && !id.strip.empty?
  id
end
fail!("central repository identifiers must be unique") unless repository_ids.uniq.length == repository_ids.length

criteria = central["acceptanceCriteria"]
fail!("central acceptanceCriteria must be a list") unless criteria.is_a?(Array)
criteria_by_id = {}
criteria.each do |criterion|
  fail!("central acceptance criteria entries must be mappings") unless criterion.is_a?(Hash)
  id = criterion["id"]
  owners = criterion["owners"] || criterion["repositoryOwners"] || []
  fail!("acceptance criterion needs an id") unless id.is_a?(String) && !id.strip.empty?
  fail!("acceptance criterion #{id} needs a verification method") unless criterion["verification"].is_a?(String) && !criterion["verification"].strip.empty?
  fail!("acceptance criterion #{id} needs at least one owner") unless owners.is_a?(Array) && !owners.empty?
  fail!("acceptance criterion #{id} references an unknown owner") unless owners.all? { |owner| repository_ids.include?(owner) }
  fail!("duplicate acceptance criterion #{id}") if criteria_by_id.key?(id)
  criteria_by_id[id] = owners
end

dependencies = central["crossRepositoryDependencies"]
fail!("central crossRepositoryDependencies must be a list") unless dependencies.is_a?(Array)
dependencies.each do |dependency|
  fail!("dependency entries must be mappings") unless dependency.is_a?(Hash)
  source = dependency["source"]
  target = dependency["target"]
  fail!("dependency needs source and target") unless repository_ids.include?(source) && repository_ids.include?(target)
  fail!("dependency #{dependency['id']} needs a reason") unless dependency["reason"].is_a?(String) && !dependency["reason"].strip.empty?
end
dependency_ids = dependencies.map { |dependency| dependency["id"] }
fail!("central dependency entries must have unique non-empty ids") unless dependency_ids.all? { |id| id.is_a?(String) && !id.strip.empty? } && dependency_ids.uniq.length == dependency_ids.length

projected_criteria = Hash.new { |hash, key| hash[key] = [] }
projected_dependencies = []
seen_projection_repositories = {}

projection_paths.each do |path|
  projection = read_plan(path)
  fail!("#{path} has a different planId") unless projection["planId"] == central["planId"]
  fail!("#{path} has a different planVersion") unless projection["planVersion"] == central["planVersion"]
  projection_repository = projection.dig("projection", "repository")
  fail!("#{path} must identify projection.repository") unless repository_ids.include?(projection_repository)
  fail!("duplicate projection for repository #{projection_repository}") if seen_projection_repositories.key?(projection_repository)
  seen_projection_repositories[projection_repository] = path
  projection_repositories = projection["repositories"]
  fail!("#{path} must contain exactly its projected repository") unless projection_repositories.is_a?(Array) && projection_repositories.length == 1
  projected_id = projection_repositories.first["id"] || projection_repositories.first["name"] || projection_repositories.first["repository"]
  fail!("#{path} repository does not match projection.repository") unless projected_id == projection_repository

  Array(projection["acceptanceCriteria"]).each do |criterion|
    id = criterion["id"]
    fail!("#{path} references unknown acceptance criterion #{id}") unless criteria_by_id.key?(id)
    fail!("#{path} assigns acceptance criterion #{id} to a non-owner") unless criteria_by_id[id].include?(projection_repository)
    projected_criteria[id] << projection_repository
  end

  Array(projection["crossRepositoryDependencies"]).each do |dependency|
    fail!("#{path} dependency entries must be mappings") unless dependency.is_a?(Hash)
    central_dependency = dependencies.find { |candidate| candidate["id"] == dependency["id"] }
    unless central_dependency
      fail!("#{path} references an unknown dependency #{dependency['id']}")
    end
    %w[source target reason].each do |field|
      fail!("#{path} changes dependency #{dependency['id']} #{field}") unless dependency[field] == central_dependency[field]
    end
    projected_dependencies << dependency["id"]
  end
end

missing_criteria = criteria_by_id.keys.reject { |id| projected_criteria.key?(id) }
fail!("acceptance criteria missing from projections: #{missing_criteria.join(', ')}") unless missing_criteria.empty?

missing_repositories = repository_ids.reject do |repository_id|
  seen_projection_repositories.key?(repository_id)
end
fail!("repositories missing projections: #{missing_repositories.join(', ')}") unless missing_repositories.empty?

puts "valid execution-plan set: #{central['planId']} v#{central['planVersion']} (#{repository_ids.length} repositories, #{criteria_by_id.length} acceptance criteria)"
