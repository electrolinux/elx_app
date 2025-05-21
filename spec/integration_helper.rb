# frozen_string_literal: true

require "fileutils"
require "open3"
require "tmpdir"

module IntegrationHelper
  # Runs a command with the specified environment and arguments.
  def run_command(cmd, *, env: {}, temp_dir: nil)
    dir = temp_dir || Dir.mktmpdir("d#{Time.now.strftime("%Y%m%d")}-#{Process.pid}-")
    FileUtils.mkdir_p(File.join(dir, "log"))
    env = { "APP_ENV" => "integration", "HOME" => dir }.merge(env)
    Open3.capture3(env, "bundle", "exec", cmd, *, chdir: Dir.pwd)
  ensure
    FileUtils.remove_entry(dir) if temp_dir.nil? && dir && Dir.exist?(dir)
  end

  # Creates a temporary directory and yields it, ensuring cleanup.
  def with_temp_dir
    dir = Dir.mktmpdir("d#{Time.now.strftime("%Y%m%d")}-#{Process.pid}-")
    yield dir
  ensure
    FileUtils.remove_entry(dir) if dir && Dir.exist?(dir)
  end

  # Expects a command to succeed and optionally yields the result.
  def expect_successful_command(cmd, *args, env: {}, temp_dir: nil)
    stdout, stderr, status = run_command(cmd, *args, env: env, temp_dir: temp_dir)
    result = { stdout: stdout, stderr: stderr, status: status }
    output = "STDOUT: #{stdout}\nSTDERR: #{stderr}"
    expect(status).to be_success, "Command failed: #{cmd} #{args.join(" ")}\n#{output}"
    yield result if block_given?
    result
  end

  # Expects a command to fail and optionally yields the result.
  def expect_failed_command(cmd, *args, env: {}, temp_dir: nil)
    stdout, stderr, status = run_command(cmd, *args, env: env, temp_dir: temp_dir)
    result = { stdout: stdout, stderr: stderr, status: status }
    output = "STDOUT: #{stdout}\nSTDERR: #{stderr}"
    expect(status).not_to be_success,
                          "Command succeeded unexpectedly: #{cmd} #{args.join(" ")}\n#{output}"
    yield result if block_given?
    result
  end
end
