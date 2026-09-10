#!/usr/bin/env ruby
# frozen_string_literal: true

require "open3"
require "rbconfig"

SCRIPT_DIR = File.expand_path(__dir__)

def run!(script)
  path = File.join(SCRIPT_DIR, script)
  stdout, stderr, status = Open3.capture3(RbConfig.ruby, path)
  print stdout unless stdout.empty?
  warn stderr unless stderr.empty?
  abort "#{script} failed with #{status.exitstatus}" unless status.success?
end

run!("test_foundation.rb")
run!("test_execution_plan_set.rb")
run!("test_workspace_discovery.rb")
run!("test_workspace_server.rb")
puts "all PlanForge tests passed"
