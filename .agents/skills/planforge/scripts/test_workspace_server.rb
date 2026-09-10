#!/usr/bin/env ruby
# frozen_string_literal: true

require "fileutils"
require "json"
require "net/http"
require "open3"
require "rbconfig"
require "tmpdir"
require "uri"

ROOT = File.expand_path(__dir__)
INITIALIZER = File.join(ROOT, "initialize_project_workspace.py")
SERVER = File.join(ROOT, "serve_workspace.py")

Dir.mktmpdir("planforge-workspace-server") do |directory|
  plan_dir = File.join(directory, "package")
  FileUtils.mkdir_p(plan_dir)
  File.write(File.join(plan_dir, "project-widget-input.json"), JSON.generate("project" => { "id" => "linear-one", "name" => "One project", "health" => "on_track" }, "summary" => { "blockers" => 0 }, "deviations" => []))
  File.write(File.join(plan_dir, "dashboard.html"), "<h1>One project</h1>")
  stdout, stderr, status = Open3.capture3("python3", INITIALIZER, "--workspace-root", directory, "--plan-id", "one", "--plan-version", "1", "--project-id", "linear-one", "--plan-dir", plan_dir)
  abort "initializer failed: #{stdout}#{stderr}" unless status.success?

  stdout, stderr, status = Open3.capture3("python3", SERVER, "--workspace-root", directory, "--check")
  abort "workspace server check failed: #{stdout}#{stderr}" unless status.success?
  payload = JSON.parse(stdout)
  project = payload.fetch("projects").fetch(0)
  abort "missing dashboard route" unless project.fetch("dashboardUrl") == "/projects/one/dashboard.html"
  abort "project should be ready" unless project.fetch("discoveryState") == "ready"

  invalid = Open3.capture3("python3", INITIALIZER, "--workspace-root", directory, "--plan-id", "../escape", "--plan-version", "1")
  abort "initializer accepted a traversing plan id" if invalid[2].success?

  project_root = File.join(directory, ".planforge", "projects", "one")
  File.write(File.join(project_root, "dashboard.html"), "<h1>One project</h1>")
  File.write(File.join(project_root, "secret.txt"), "sensitive")
  server_in, server_out, server_err, wait = Open3.popen3("python3", SERVER, "--workspace-root", directory, "--auth-token", "test-token", "--port", "0")
  begin
    printed_url = server_out.gets&.strip
    parsed_base = printed_url && URI.parse(printed_url)
    base_url = parsed_base && "#{parsed_base.scheme}://#{parsed_base.host}:#{parsed_base.port}"
    abort "workspace server did not start" unless base_url&.start_with?("http://")
    dashboard_uri = URI.parse("#{base_url}/projects/one/dashboard.html")
    unauthorized = Net::HTTP.get_response(dashboard_uri)
    abort "project dashboard was served without authorization" unless unauthorized.code == "401"
    request = Net::HTTP::Get.new(dashboard_uri)
    request["Authorization"] = "Bearer test-token"
    authorized = Net::HTTP.start(dashboard_uri.hostname, dashboard_uri.port) { |http| http.request(request) }
    abort "authorized project dashboard was rejected" unless authorized.code == "200"
    secret_uri = URI.parse("#{base_url}/projects/one/secret.txt")
    request = Net::HTTP::Get.new(secret_uri)
    request["Authorization"] = "Bearer test-token"
    secret = Net::HTTP.start(secret_uri.hostname, secret_uri.port) { |http| http.request(request) }
    abort "workspace server exposed a non-dashboard project file" unless secret.code == "403"
    nested_dir = File.join(project_root, "nested")
    FileUtils.mkdir_p(nested_dir)
    File.write(File.join(nested_dir, "dashboard.html"), "nested")
    nested_uri = URI.parse("#{base_url}/projects/one/nested/dashboard.html")
    request = Net::HTTP::Get.new(nested_uri)
    request["Authorization"] = "Bearer test-token"
    nested = Net::HTTP.start(nested_uri.hostname, nested_uri.port) { |http| http.request(request) }
    abort "workspace server exposed a nested dashboard resource" unless nested.code == "403"
  ensure
    server_in.close unless server_in.closed?
    Process.kill("TERM", wait.pid) rescue nil
    wait.value
    server_out.close unless server_out.closed?
    server_err.close unless server_err.closed?
  end
end

puts "workspace server tests passed"
