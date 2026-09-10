#!/usr/bin/env ruby
# frozen_string_literal: true

require "fileutils"
require "open3"
require "optparse"
require "pathname"
require "rbconfig"
require "tmpdir"
require "yaml"

SCRIPT_DIR = File.expand_path(__dir__)
GENERATOR = File.join(SCRIPT_DIR, "generate_execution_plans.rb")
VALIDATOR = File.join(SCRIPT_DIR, "validate_execution_plan.rb")
SET_VALIDATOR = File.join(SCRIPT_DIR, "validate_execution_plan_set.rb")

def fail!(message)
  warn "execution-plan freeze failed: #{message}"
  exit 1
end

def slug(value)
  value.to_s.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-|-\z/, "")
end

def repository_path_for(path, repository_root, repository_id)
  fail!("repository #{repository_id} path must be relative to --repository-root") if Pathname.new(path).absolute?
  expanded_path = File.expand_path(path, repository_root)
  resolved_path = File.exist?(expanded_path) ? File.realpath(expanded_path) : expanded_path
  unless resolved_path == repository_root || resolved_path.start_with?("#{repository_root}#{File::SEPARATOR}")
    fail!("repository #{repository_id} path escapes --repository-root")
  end
  resolved_path
end

options = {}
OptionParser.new do |parser|
  parser.banner = "Usage: freeze_execution_plan.rb --input INPUT.json --output-dir OUTPUT_DIR [--repository-root PATH]"
  parser.on("--input PATH", "Normalized frozen-plan JSON input") { |value| options[:input] = value }
  parser.on("--output-dir PATH", "Directory for generated artifacts") { |value| options[:output_dir] = value }
  parser.on("--repository-root PATH", "Workspace root used to write projections into each repository") { |value| options[:repository_root] = value }
  parser.on("--skip-missing-repositories", "Skip repository-local output when a repository path is unavailable") { options[:skip_missing_repositories] = true }
  parser.on("--force", "Replace an existing output directory") { options[:force] = true }
end.parse!

fail!("--input is required") unless options[:input]
fail!("--output-dir is required") unless options[:output_dir]

def run_script(script, *arguments)
  stdout, stderr, status = Open3.capture3(RbConfig.ruby, script, *arguments)
  warn stderr unless stderr.empty?
  fail!(stdout.empty? ? "#{File.basename(script)} exited with #{status.exitstatus}" : stdout.strip) unless status.success?
  puts stdout unless stdout.empty?
end

output_dir = File.expand_path(options[:output_dir])
if File.exist?(output_dir) && !options[:force]
  fail!("output directory already exists; choose a new path or pass --force")
end
staging_dir = if options[:force] && File.exist?(output_dir)
                Dir.mktmpdir(".#{File.basename(output_dir)}.", File.dirname(output_dir))
              else
              output_dir
              end
if options[:repository_root]
  fail!("repository root must be an existing directory") unless Dir.exist?(options[:repository_root])
  options[:repository_root] = File.realpath(options[:repository_root])
end
if staging_dir != output_dir
  at_exit { FileUtils.rm_rf(staging_dir) if File.exist?(staging_dir) }
end
generator_arguments = ["--input", options[:input], "--output-dir", staging_dir]
generator_arguments.concat(["--repository-root", options[:repository_root]]) if options[:repository_root]
generator_arguments << "--skip-missing-repositories" if options[:skip_missing_repositories]
run_script(GENERATOR, *generator_arguments)
input_path = File.expand_path(options[:input])
manifest_copy = File.join(staging_dir, "freeze-manifest.json")
FileUtils.cp(input_path, manifest_copy) unless input_path == manifest_copy
central = File.join(staging_dir, "execution-plan.yaml")
projections = File.join(staging_dir, "repositories")
run_script(VALIDATOR, central)
Dir.glob(File.join(projections, "**", "execution-plan.yaml")).sort.each do |projection|
  run_script(VALIDATOR, projection)
end
run_script(SET_VALIDATOR, "--central", central, "--projections", projections)

if options[:repository_root]
  central_plan = YAML.safe_load(File.read(central), permitted_classes: [], aliases: false)
  central_plan.fetch("repositories").each do |repository|
    repository_path = repository_path_for(repository.fetch("path"), options[:repository_root], repository.fetch("id") { repository.fetch("name") })
    local_plan = File.join(repository_path, ".planforge", slug(central_plan.fetch("planId")), "execution-plan.yaml")
    unless File.file?(local_plan)
      next if options[:skip_missing_repositories]
      fail!("repository-local projection missing at #{local_plan}")
    end
    run_script(VALIDATOR, local_plan)
  end
end

if staging_dir != output_dir
  backup_dir = nil
  begin
    if File.exist?(output_dir)
      backup_dir = Dir.mktmpdir(".#{File.basename(output_dir)}.backup.", File.dirname(output_dir))
      FileUtils.rm_rf(backup_dir)
      FileUtils.mv(output_dir, backup_dir)
    end
    FileUtils.mv(staging_dir, output_dir)
    FileUtils.rm_rf(backup_dir) if backup_dir
  rescue StandardError => e
    FileUtils.rm_rf(output_dir) if File.exist?(output_dir) && output_dir != staging_dir
    FileUtils.mv(backup_dir, output_dir) if backup_dir && File.exist?(backup_dir) && !File.exist?(output_dir)
    FileUtils.rm_rf(staging_dir) if File.exist?(staging_dir)
    fail!("could not replace output directory safely: #{e.message}")
  end
end

puts "frozen execution-plan artifacts: #{output_dir}"
