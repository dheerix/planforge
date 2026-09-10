#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "fileutils"
require "optparse"
require "pathname"
require "yaml"

def fail!(message)
  warn "execution-plan generation failed: #{message}"
  exit 1
end

options = {}
OptionParser.new do |parser|
  parser.banner = "Usage: generate_execution_plans.rb --input INPUT.json --output-dir OUTPUT_DIR [--repository-root PATH]"
  parser.on("--input PATH", "Normalized frozen-plan JSON input") { |value| options[:input] = value }
  parser.on("--output-dir PATH", "Directory for central and repository artifacts") { |value| options[:output_dir] = value }
  parser.on("--repository-root PATH", "Workspace root used to write projections into each repository") { |value| options[:repository_root] = value }
  parser.on("--skip-missing-repositories", "Skip repository-local output when a repository path is unavailable") { options[:skip_missing_repositories] = true }
end.parse!

fail!("--input is required") unless options[:input]
fail!("--output-dir is required") unless options[:output_dir]

input = JSON.parse(File.read(options[:input]))
fail!("input root must be a JSON object") unless input.is_a?(Hash)

%w[planId planVersion feature repositories workflow acceptanceCriteria].each do |key|
  fail!("input is missing #{key}") unless input.key?(key)
end

fail!("repositories must be a non-empty array") unless input["repositories"].is_a?(Array) && !input["repositories"].empty?
fail!("acceptanceCriteria must be an array") unless input["acceptanceCriteria"].is_a?(Array)

repository_ids = input["repositories"].map do |repository|
  fail!("each repository must be an object") unless repository.is_a?(Hash)
  id = repository["id"] || repository["name"]
  fail!("each repository needs id or name") unless id.is_a?(String) && !id.strip.empty?
  id
end
fail!("repository identifiers must be unique") unless repository_ids.uniq.length == repository_ids.length

def repository_id_for(repository)
  repository["id"] || repository["name"]
end

def slug(value)
  value.to_s.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-|-\z/, "")
end

def write_yaml(path, value)
  File.write(path, value.to_yaml(line_width: -1))
end

def acceptance_criteria_for(repository_id, criteria)
  criteria.select do |criterion|
    owners = criterion["owners"] || criterion["repositoryOwners"] || []
    owners.include?(repository_id)
  end
end

def dependency_for(repository_id, dependency)
  dependency["source"] == repository_id || dependency["target"] == repository_id
end

def repository_path_for(repository, repository_root)
  path = repository["path"]
  fail!("repository #{repository_id_for(repository)} needs path for repository-local output") unless path.is_a?(String) && !path.strip.empty?
  fail!("repository #{repository_id_for(repository)} path must be relative to --repository-root") if Pathname.new(path).absolute?

  repository_root = File.realpath(repository_root)
  expanded_path = File.expand_path(path, repository_root)
  resolved_path = File.exist?(expanded_path) ? File.realpath(expanded_path) : expanded_path
  unless resolved_path == repository_root || resolved_path.start_with?("#{repository_root}#{File::SEPARATOR}")
    fail!("repository #{repository_id_for(repository)} path escapes --repository-root")
  end
  resolved_path
end

def ticket_markdown_for(central, tickets)
  ticket_markdown = [
    "# #{central.dig('feature', 'name') || central['planId']} — Repository Tickets",
    "",
    "Plan ID: `#{central['planId']}`  ",
    "Plan version: `#{central['planVersion']}`",
    ""
  ]
  tickets.each_with_index do |ticket, index|
    ticket_markdown.concat([
      "## Ticket #{index + 1} — #{ticket.fetch('title')}",
      "",
      "### Why",
      "",
      ticket.fetch("why", "Not provided."),
      "",
      "### Implementation slice",
      "",
      ticket.fetch("implementationSlice", "Not provided."),
      "",
      "### Dependencies",
      "",
      *(Array(ticket.fetch("dependencies", [])).map { |dependency| "- #{dependency}" }.then { |items| items.empty? ? ["- None"] : items }),
      "",
      "### Acceptance criteria",
      "",
      *(Array(ticket.fetch("acceptanceCriteria", [])).map { |criterion| "- #{criterion}" }.then { |items| items.empty? ? ["- None"] : items }),
      "",
      "### Non-goals",
      "",
      *(Array(ticket.fetch("nonGoals", [])).map { |non_goal| "- #{non_goal}" }.then { |items| items.empty? ? ["- None"] : items }),
      ""
    ])
  end
  ticket_markdown.join("\n")
end

output_dir = File.expand_path(options[:output_dir])
repository_root = options[:repository_root] && File.expand_path(options[:repository_root])
if repository_root
  fail!("repository root must be an existing directory") unless Dir.exist?(repository_root)
  repository_root = File.realpath(repository_root)
end
repositories = input["repositories"]
dependencies = input.fetch("crossRepositoryDependencies", [])
criteria = input["acceptanceCriteria"]

central = input.reject { |key, _| key == "repositoryTickets" }
central["status"] ||= "frozen"
central["schemaVersion"] ||= "1.0"
central["canonicalPlan"] ||= { "system" => "linear" }
central["freeze"] ||= { "decisionsImmutable" => true }
FileUtils.mkdir_p(output_dir) unless Dir.exist?(output_dir)
write_yaml(File.join(output_dir, "execution-plan.yaml"), central)

repositories.each do |repository|
  id = repository_id_for(repository)
  projection = {
    "schemaVersion" => central["schemaVersion"],
    "planId" => central["planId"],
    "planVersion" => central["planVersion"],
    "status" => central["status"],
    "canonicalPlan" => central["canonicalPlan"],
    "projection" => { "repository" => id },
    "feature" => central["feature"],
    "scope" => central["scope"] || { "included" => [], "excluded" => [] },
    "repositories" => [repository],
    "sharedDecisions" => central.fetch("sharedDecisions", []),
    "crossRepositoryDependencies" => dependencies.select { |dependency| dependency_for(id, dependency) },
    "workflow" => central["workflow"],
    "executionOrder" => central.fetch("executionOrder", []),
    "acceptanceCriteria" => acceptance_criteria_for(id, criteria),
    "artifacts" => central.fetch("artifacts", {}),
    "estimates" => central.fetch("estimates", {}),
    "exceptions" => central.fetch("exceptions", []),
    "freeze" => central["freeze"]
  }

  repository_dir = File.join(output_dir, "repositories", slug(id))
  FileUtils.mkdir_p(repository_dir)
  write_yaml(File.join(repository_dir, "execution-plan.yaml"), projection)

  tickets = input.fetch("repositoryTickets", []).select do |ticket|
    (ticket["repository"] || ticket["repositoryId"]) == id
  end
  ticket_markdown = ticket_markdown_for(central, tickets)
  File.write(File.join(repository_dir, "tickets.md"), ticket_markdown)

  next unless repository_root

  repository_path = repository_path_for(repository, repository_root)
  unless Dir.exist?(repository_path)
    if options[:skip_missing_repositories]
      warn "skipping repository-local output for #{id}: directory not found at #{repository_path}"
      next
    end
    fail!("repository #{id} directory not found at #{repository_path}")
  end

  local_output_dir = File.join(repository_path, ".planforge", slug(central["planId"]))
  FileUtils.mkdir_p(local_output_dir)
  write_yaml(File.join(local_output_dir, "execution-plan.yaml"), projection)
  File.write(File.join(local_output_dir, "tickets.md"), ticket_markdown)
  puts "wrote repository-local projection: #{local_output_dir}"
end

puts "generated execution plan: #{central['planId']} v#{central['planVersion']} (#{repositories.length} repositories)"
