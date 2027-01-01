# frozen_string_literal: true

# Copyright (c) 2021-2027, didier Belot :)

require "open3"
require "timeout"

require "elx_app"

module ElxApp
  ##
  # Helper class to run external commands and pipelines
  # with logging and error handling.
  #
  class Cli
    include Log
    include CliHelper

    attr_reader :logger, :env, :output, :error, :status, :running_processes

    # Initializes a Cli instance.
    # @param logger [Logger, nil] Logger for command execution (default: nil).
    # @param env [Hash] Environment variables for commands (default: { "LC_ALL" => "C" }).
    def initialize(logger: nil, env: { "LC_ALL" => "C" })
      @logger = logger
      @env = env
      @running_processes = []
    end

    # Runs a single command and captures its output, error, and status.
    # @param command [String, Array<String>] Command to run (string or array of arguments).
    # @param options [Hash] Configuration options for command execution.
    # @option options [Boolean] :raise_on_error Raise CliError on failure (default: true).
    # @option options [String] :log_level Log level for command execution (default: "debug").
    # @option options [Boolean] :log_return Log command output (default: false).
    # @option options [Numeric, nil] :timeout Timeout in seconds for command execution (default: nil).
    # @param opts [Hash] Additional options for Open3.capture3 (e.g., chdir, stdin_data).
    # @return [String] Command output (stdout).
    # @raise [CliError] If raise_on_error is true and the command fails.
    # @raise [Timeout::Error] If timeout is exceeded.
    def run(*command, **options)
      config = extract_run_options(options)
      cmd = normalize_command(command)

      with_logging("Cli::run #{cmd.join(" ")}", level: config[:log_level], log_return: config[:log_return]) do
        execute_command(cmd, config)
        validate_command_result(config[:raise_on_error])
        @output.force_encoding("UTF-8")
      end
    end

    # Runs a pipeline of commands, piping output from one to the next.
    # @param commands [Array<String, Array<String>>] Commands to run in sequence.
    # @param raise_on_error [Boolean] Raise CliError on failure (default: true).
    # @param log_level [String] Log level for pipeline execution (default: "debug").
    # @param timeout [Numeric, nil] Timeout in seconds for pipeline execution (default: nil).
    # @param opts [Hash] Additional options for Open3.pipeline_r (e.g., chdir).
    # @return [String] Output of the last command in the pipeline.
    # @raise [CliError] If raise_on_error is true and any command fails.
    # @raise [Timeout::Error] If timeout is exceeded.
    def pipeline(*commands, raise_on_error: true, log_level: "debug", timeout: nil, **opts)
      return empty_output if commands.empty?

      cmds = normalize_pipeline(commands)
      if timeout
        execute_pipeline_with_timeout(cmds, timeout, raise_on_error, log_level, opts)
      else
        execute_pipeline(cmds, raise_on_error, log_level, opts)
      end
    rescue Errno::ENOENT => e
      handle_pipeline_error(e.message, raise_on_error, log_level)
    end

    # Terminates all running processes gracefully.
    # Sends SIGTERM first, then SIGKILL if processes don't terminate.
    # @param grace_period [Numeric] Time to wait before sending SIGKILL (default: 5 seconds).
    def cleanup_processes(grace_period: 5)
      return if @running_processes.empty?

      logger&.debug("Cleaning up #{@running_processes.length} running processes")
      send_term_signals
      wait_for_graceful_termination(grace_period)
      force_kill_remaining_processes
      @running_processes.clear
    end

    private

    # Executes a pipeline without timeout.
    # @param cmds [Array<Array<String>>] Commands to execute.
    # @param raise_on_error [Boolean] Whether to raise on error.
    # @param log_level [String] Log level.
    # @param opts [Hash] Options for Open3.pipeline_r.
    # @return [String] Pipeline output.
    def execute_pipeline(cmds, raise_on_error, log_level, opts)
      pipeline_str = cmds.map { |c| c.join(" ") }.join(" | ")
      with_logging("Cli::pipeline [#{pipeline_str}]", level: log_level) do
        stdout, statuses = Open3.pipeline_r(*cmds.map { |c| [env, *c] }, **opts)
        process_pipeline_result(stdout, statuses, raise_on_error, log_level, cmds)
      end
    end

    # Sends TERM signals to all running processes
    def send_term_signals
      @running_processes.each do |pid|
        Process.kill("TERM", pid)
        logger&.debug("Sent SIGTERM to process #{pid}")
      rescue Errno::ESRCH
        # Process already terminated
      rescue Errno::EPERM
        logger&.warn("No permission to terminate process #{pid}")
      end
    end

    # Waits for processes to terminate gracefully
    # @param grace_period [Numeric] Time to wait before giving up
    def wait_for_graceful_termination(grace_period)
      start_time = Time.now
      while Time.now - start_time < grace_period && !@running_processes.empty?
        @running_processes.reject! do |pid|
          Process.kill(0, pid) # Check if process still exists
          false # Process still running
        rescue Errno::ESRCH
          logger&.debug("Process #{pid} terminated gracefully")
          true # Process terminated, remove from list
        end
        sleep(0.1) unless @running_processes.empty?
      end
    end

    # Force kills any remaining processes
    def force_kill_remaining_processes
      @running_processes.each do |pid|
        Process.kill("KILL", pid)
        logger&.warn("Force killed process #{pid}")
      rescue Errno::ESRCH
        # Process already terminated
      rescue Errno::EPERM
        logger&.warn("No permission to force kill process #{pid}")
      end
    end
  end
end
