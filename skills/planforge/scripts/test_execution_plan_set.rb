#!/usr/bin/env ruby
# frozen_string_literal: true

require "fileutils"
require "json"
require "open3"
require "rbconfig"
require "tmpdir"
require "yaml"

ROOT = File.expand_path(__dir__)
FREEZER = File.join(ROOT, "freeze_execution_plan.rb")
REGENERATOR = File.join(ROOT, "regenerate_machine_plan.rb")
VALIDATOR = File.join(ROOT, "validate_execution_plan_set.rb")
INPUT = File.join(ROOT, "fixtures", "execution-plan-input.json")

def command(*args)
  stdout, stderr, status = Open3.capture3(RbConfig.ruby, *args)
  [stdout, stderr, status]
end

def expect_success(*args)
  stdout, stderr, status = command(*args)
  abort "expected success, got #{status.exitstatus}: #{stdout}#{stderr}" unless status.success?
end

def expect_failure(label, *args)
  stdout, stderr, status = command(*args)
  abort "expected failure for #{label}" if status.success?
  puts "passed: #{label}"
end

Dir.mktmpdir("planforge-execution-plan-test") do |directory|
  generated = File.join(directory, "generated")
  expect_success(FREEZER, "--input", INPUT, "--output-dir", generated, "--force")
  central = File.join(generated, "execution-plan.yaml")
  projections = File.join(generated, "repositories")
  abort "missing saved freeze manifest" unless File.file?(File.join(generated, "freeze-manifest.json"))
  expect_success(VALIDATOR, "--central", central, "--projections", projections)

  local_workspace = File.join(directory, "workspace")
  local_input = File.join(directory, "local-input.json")
  local_plan_output = File.join(directory, "local-generated")
  local_plan = JSON.parse(File.read(INPUT))
  local_plan["repositories"].each do |repository|
    repository["path"] = repository.fetch("id")
    FileUtils.mkdir_p(File.join(local_workspace, repository["path"]))
  end
  File.write(local_input, JSON.pretty_generate(local_plan))
  expect_success(
    FREEZER,
    "--input", local_input,
    "--output-dir", local_plan_output,
    "--repository-root", local_workspace,
    "--force"
  )
  local_plan["repositories"].each do |repository|
    repository_id = repository.fetch("id")
    local_projection = File.join(local_workspace, repository_id, ".planforge", local_plan.fetch("planId"), "execution-plan.yaml")
    local_tickets = File.join(local_workspace, repository_id, ".planforge", local_plan.fetch("planId"), "tickets.md")
    abort "missing repository-local projection for #{repository_id}" unless File.file?(local_projection)
    abort "missing repository-local tickets for #{repository_id}" unless File.file?(local_tickets)
  end

  package_dir = File.join(directory, "package")
  FileUtils.mkdir_p(package_dir)
  FileUtils.cp(local_input, File.join(package_dir, "freeze-manifest.json"))
  expect_success(
    REGENERATOR,
    "--plan-dir", package_dir,
    "--workspace-root", local_workspace,
    "--skip-missing-repositories"
  )
  abort "regenerator did not create central plan" unless File.file?(File.join(package_dir, "generated", "execution-plan.yaml"))

  legacy_package_dir = File.join(directory, "legacy-package")
  FileUtils.mkdir_p(legacy_package_dir)
  FileUtils.cp_r(local_plan_output, File.join(legacy_package_dir, "generated"))
  FileUtils.rm(File.join(legacy_package_dir, "generated", "freeze-manifest.json"))
  expect_success(
    REGENERATOR,
    "--plan-dir", legacy_package_dir,
    "--workspace-root", local_workspace
  )

  missing_repository = local_plan.fetch("repositories").last.fetch("id")
  FileUtils.rm_rf(File.join(local_workspace, missing_repository))
  expect_failure(
    "missing repository without skip",
    FREEZER,
    "--input", local_input,
    "--output-dir", File.join(directory, "missing-repository-output"),
    "--repository-root", local_workspace,
    "--force"
  )
  expect_success(
    FREEZER,
    "--input", local_input,
    "--output-dir", File.join(directory, "skipped-repository-output"),
    "--repository-root", local_workspace,
    "--skip-missing-repositories",
    "--force"
  )

  scenarios = {
    "stale plan version" => lambda {
      path = File.join(projections, "storefront-ui", "execution-plan.yaml")
      plan = YAML.safe_load(File.read(path))
      plan["planVersion"] = 1
      File.write(path, plan.to_yaml)
    },
    "missing repository projection" => lambda {
      FileUtils.rm(File.join(projections, "inventory-service", "execution-plan.yaml"))
    },
    "acceptance criterion assigned to wrong repository" => lambda {
      path = File.join(projections, "storefront-ui", "execution-plan.yaml")
      plan = YAML.safe_load(File.read(path))
      plan["acceptanceCriteria"] << { "id" => "AC-002", "verification" => "wrong owner" }
      File.write(path, plan.to_yaml)
    },
    "unknown dependency" => lambda {
      path = File.join(projections, "storefront-ui", "execution-plan.yaml")
      plan = YAML.safe_load(File.read(path))
      plan["crossRepositoryDependencies"] << { "id" => "DEP-404" }
      File.write(path, plan.to_yaml)
    },
    "duplicate repository projection" => lambda {
      duplicate = File.join(projections, "duplicate-repo")
      FileUtils.mkdir_p(duplicate)
      FileUtils.cp(File.join(projections, "storefront-ui", "execution-plan.yaml"), File.join(duplicate, "execution-plan.yaml"))
    }
  }

  scenarios.each do |label, mutation|
    FileUtils.rm_rf(generated)
    expect_success(FREEZER, "--input", INPUT, "--output-dir", generated, "--force")
    mutation.call
    expect_failure(label, VALIDATOR, "--central", central, "--projections", projections)
  end
end

puts "all execution-plan set tests passed"
