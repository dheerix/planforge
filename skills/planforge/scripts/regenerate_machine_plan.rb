#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "fileutils"
require "open3"
require "optparse"
require "pathname"
require "rbconfig"
require "yaml"

SCRIPT_DIR = File.expand_path(__dir__)
FREEZER = File.join(SCRIPT_DIR, "freeze_execution_plan.rb")
SET_VALIDATOR = File.join(SCRIPT_DIR, "validate_execution_plan_set.rb")

def fail!(message)
  warn "machine-plan regeneration failed: #{message}"
  exit 1
end

def run_script(script, *arguments)
  stdout, stderr, status = Open3.capture3(RbConfig.ruby, script, *arguments)
  warn stderr unless stderr.empty?
  fail!(stdout.empty? ? "#{File.basename(script)} exited with #{status.exitstatus}" : stdout.strip) unless status.success?
  puts stdout unless stdout.empty?
end

def slug(value)
  value.to_s.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-|\z/, "")
end

def repository_path_for(path, repository_root, repository_id)
  fail!("repository #{repository_id} path must be relative to --workspace-root") if Pathname.new(path).absolute?
  expanded_path = File.expand_path(path, repository_root)
  resolved_path = File.exist?(expanded_path) ? File.realpath(expanded_path) : expanded_path
  unless resolved_path == repository_root || resolved_path.start_with?("#{repository_root}#{File::SEPARATOR}")
    fail!("repository #{repository_id} path escapes --workspace-root")
  end
  resolved_path
end

options = {}
OptionParser.new do |parser|
  parser.banner = "Usage: regenerate_machine_plan.rb --plan-dir PLAN_DIR --workspace-root PATH [--input MANIFEST.json]"
  parser.on("--plan-dir PATH", "Frozen PlanForge output directory") { |value| options[:plan_dir] = value }
  parser.on("--input PATH", "Optional normalized frozen-plan manifest; defaults to the saved manifest") { |value| options[:input] = value }
  parser.on("--output-dir PATH", "Machine-plan output directory; defaults to PLAN_DIR/generated") { |value| options[:output_dir] = value }
  parser.on("--workspace-root PATH", "Workspace root used to write projections into each repository") { |value| options[:workspace_root] = value }
  parser.on("--skip-missing-repositories", "Explicitly skip unavailable repository checkouts") { options[:skip_missing_repositories] = true }
end.parse!

fail!("--plan-dir is required") unless options[:plan_dir]
fail!("--workspace-root is required") unless options[:workspace_root]

plan_dir = File.expand_path(options[:plan_dir])
fail!("plan directory not found at #{plan_dir}") unless Dir.exist?(plan_dir)

input_path = if options[:input]
               candidate = File.expand_path(options[:input])
               fail!("frozen manifest not found at #{candidate}") unless File.file?(candidate)
               candidate
             else
               candidates = [
                 File.join(plan_dir, "freeze-manifest.json"),
                 File.join(plan_dir, "generated", "freeze-manifest.json")
               ]
               candidates.find { |candidate| File.file?(candidate) }
             end

output_dir = File.expand_path(options[:output_dir] || File.join(plan_dir, "generated"))
workspace_root = File.expand_path(options[:workspace_root])
fail!("workspace root must be an existing directory") unless Dir.exist?(workspace_root)
workspace_root = File.realpath(workspace_root)

if input_path
  manifest = JSON.parse(File.read(input_path))
  fail!("frozen manifest root must be a JSON object") unless manifest.is_a?(Hash)
  fail!("the referenced plan is not frozen") unless manifest["status"] == "frozen" || manifest.dig("freeze", "decisionsImmutable") == true
  fail!("frozen manifest is missing planId") unless manifest["planId"].is_a?(String) && !manifest["planId"].empty?
  fail!("frozen manifest is missing planVersion") unless manifest.key?("planVersion")

  arguments = [
    RbConfig.ruby,
    FREEZER,
    "--input", input_path,
    "--output-dir", output_dir,
    "--repository-root", workspace_root,
    "--force"
  ]
  arguments << "--skip-missing-repositories" if options[:skip_missing_repositories]
  stdout, stderr, status = Open3.capture3(*arguments)
  warn stderr unless stderr.empty?
  fail!(stdout.empty? ? "freeze_execution_plan.rb exited with #{status.exitstatus}" : stdout.strip) unless status.success?
  puts stdout unless stdout.empty?
  puts "regenerated machine plans: #{manifest['planId']} v#{manifest['planVersion']}"
  exit 0
end

central = File.join(output_dir, "execution-plan.yaml")
projections = File.join(output_dir, "repositories")
fail!("saved manifest not found and machine-plan archive is missing at #{central}") unless File.file?(central)
run_script(SET_VALIDATOR, "--central", central, "--projections", projections)
central_plan = YAML.safe_load(File.read(central), permitted_classes: [], aliases: false)
fail!("central execution plan root must be a YAML object") unless central_plan.is_a?(Hash)
fail!("central execution plan is not frozen") unless central_plan["status"] == "frozen"

central_plan.fetch("repositories").each do |repository|
  repository_id = repository.fetch("id") { repository.fetch("name") }
  repository_path = repository.fetch("path")
  repository_root_path = repository_path_for(repository_path, workspace_root, repository_id)
  unless Dir.exist?(repository_root_path)
    if options[:skip_missing_repositories]
      warn "skipping repository-local output for #{repository_id}: directory not found at #{repository_root_path}"
      next
    end
    fail!("repository #{repository_id} directory not found at #{repository_root_path}")
  end

  projection_dir = File.join(projections, slug(repository_id))
  projection = File.join(projection_dir, "execution-plan.yaml")
  tickets = File.join(projection_dir, "tickets.md")
  fail!("repository projection missing at #{projection}") unless File.file?(projection)
  fail!("repository ticket pack missing at #{tickets}") unless File.file?(tickets)

  local_output_dir = File.join(repository_root_path, ".planforge", slug(central_plan.fetch("planId")))
  FileUtils.mkdir_p(local_output_dir)
  FileUtils.cp(projection, File.join(local_output_dir, "execution-plan.yaml"))
  FileUtils.cp(tickets, File.join(local_output_dir, "tickets.md"))
  puts "synced repository-local projection: #{local_output_dir}"
end

puts "synced machine plans: #{central_plan['planId']} v#{central_plan['planVersion']}"
