#!/usr/bin/env ruby
# frozen_string_literal: true

require "fileutils"
require "json"
require "open3"
require "rbconfig"
require "tmpdir"

ROOT = File.expand_path(__dir__)
INITIALIZER = File.join(ROOT, "initialize_project_workspace.py")
DISCOVERER = File.join(ROOT, "discover_workspace.py")

def python(*args)
  Open3.capture3("python3", *args)
end

def expect_success(*args)
  stdout, stderr, status = python(*args)
  abort "expected success, got #{status.exitstatus}: #{stdout}#{stderr}" unless status.success?
  stdout
end

def discover(root)
  JSON.parse(expect_success(DISCOVERER, "--workspace-root", root))
end

Dir.mktmpdir("planforge-workspace-discovery") do |directory|
  empty = discover(directory)
  abort "empty workspace should have no projects" unless empty.fetch("projects").empty?

  plan_dir = File.join(directory, "output", "alpha")
  FileUtils.mkdir_p(plan_dir)
  File.write(
    File.join(plan_dir, "project-widget-input.json"),
    JSON.generate(
      "project" => { "id" => "linear-alpha", "name" => "Alpha project", "health" => "at_risk", "lastSynced" => "2026-09-07T12:00:00Z" },
      "summary" => { "blockers" => 2 },
      "deviations" => [{ "id" => "DEV-001" }]
    )
  )
  expect_success(INITIALIZER, "--workspace-root", directory, "--plan-id", "alpha", "--plan-version", "2", "--project-id", "linear-alpha", "--display-name", "Alpha project", "--plan-dir", plan_dir)
  external_plan_dir = Dir.mktmpdir("planforge-external-plan")
  begin
    external = python(INITIALIZER, "--workspace-root", directory, "--plan-id", "external", "--plan-version", "1", "--plan-dir", external_plan_dir)
    abort "initializer accepted an external plan directory" if external[2].success?
  ensure
    FileUtils.rm_rf(external_plan_dir)
  end

  one = discover(directory)
  alpha = one.fetch("projects").find { |project| project.fetch("planId") == "alpha" }
  abort "single project was not discovered" unless alpha
  abort "snapshot metadata was not indexed" unless alpha.fetch("discoveryState") == "ready" && alpha.fetch("blockers") == 2 && alpha.fetch("deviations") == 1

  expect_success(INITIALIZER, "--workspace-root", directory, "--plan-id", "beta", "--plan-version", "1", "--project-id", "linear-beta")
  FileUtils.mkdir_p(File.join(directory, ".planforge", "projects", "broken"))
  many = discover(directory)
  abort "multi-project discovery should retain valid and invalid projects" unless many.fetch("projects").map { |project| project.fetch("planId") }.sort == %w[alpha beta broken]
  beta = many.fetch("projects").find { |project| project.fetch("planId") == "beta" }
  abort "state-only project was not marked" unless beta.fetch("discoveryState") == "state_only"
  broken = many.fetch("projects").find { |project| project.fetch("planId") == "broken" }
  abort "invalid project was not preserved" unless broken && broken.fetch("discoveryState") == "invalid"
  abort "broken project should be reported" unless many.fetch("errors").any? { |error| error.fetch("path").end_with?("/broken") }
  abort "workspace registry was not created" unless File.file?(File.join(directory, ".planforge", "workspace.sqlite3"))

  FileUtils.rm_rf(File.join(directory, ".planforge", "projects", "beta"))
  missing = discover(directory)
  beta = missing.fetch("projects").find { |project| project.fetch("planId") == "beta" }
  abort "removed project should be retained as missing" unless beta && beta.fetch("discoveryState") == "missing"
end

puts "workspace discovery tests passed"
