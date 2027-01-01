# frozen_string_literal: true

# Copyright (c) 2025-2027, didier Belot :)

require "open3"
require "shellwords"
require "timeout"

require "elx_app"

module ElxApp
  ##
  # Helper module for CLI command execution utilities.
  #
  # Contains methods for command normalization, pipeline processing,
  # process management, and timeout handling.
  #
  module CliHelper
    private

    # Normalizes a command to an array of non-empty strings.
    # @param command [String, Array<String>] Command to normalize.
    # @return [Array<String>] Normalized command.
    # @raise [CliError] If the command is empty.
    def normalize_command(command)
      arguments = Array(command).flatten
      cmd = if arguments.length == 1 && arguments.first.is_a?(String)
              Shellwords.split(arguments.first)
            else
              arguments.map(&:to_s).reject(&:empty?)
            end
      raise CliError, "Empty command" if cmd.empty?

      cmd
    end

    # Normalizes a pipeline to an array of commands.
    # @param commands [Array<String, Array<String>>] Commands to normalize.
    # @return [Array<Array<String>>] Normalized pipeline.
    # @raise [CliError] If fewer than two commands are provided.
    def normalize_pipeline(commands)
      pipes = split_commands(commands)
      cmds = Array(pipes).reject(&:empty?)
      raise CliError, "Pipeline requires at least 2 commands" if cmds.length < 2

      cmds
    end

    # Splits commands into a pipeline, handling pipe characters in strings.
    # @param cmds [Array<String, Array<String>>] Commands to split.
    # @return [Array<Array<String>>] Array of normalized commands.
    def split_commands(cmds)
      return pipes_from_string(cmds[0]) if cmds.length == 1 && cmds[0].is_a?(String) && cmds[0].include?("|")

      Array(cmds).map { |p| normalize_command(p) }
    end

    # Splits a string containing pipe characters into commands.
    # @param command [String] Command string with pipes.
    # @return [Array<Array<String>>] Array of normalized commands.
    def pipes_from_string(command)
      command.split(/\s*\|\s*/).map { |part| Shellwords.split(part) }
    end

    # Returns an empty UTF-8 encoded string.
    # @return [String] Empty UTF-8 string.
    def empty_output
      String.new.force_encoding("UTF-8")
    end

    # Processes pipeline result and handles success/failure.
    # @param stdout [IO] Standard output stream.
    # @param statuses [Array] Process statuses.
    # @param raise_on_error [Boolean] Whether to raise on error.
    # @param log_level [String] Log level for errors.
    # @param cmds [Array] Commands that were executed.
    # @return [String] Pipeline output or empty string on failure.
    def process_pipeline_result(stdout, statuses, raise_on_error, log_level, cmds)
      @output = stdout.read
      @status = statuses.last&.value
      return @output.force_encoding("UTF-8") if statuses.all? { |s| s.value.success? }

      handle_pipeline_failure(statuses, raise_on_error, log_level, cmds)
    end

    # Handles pipeline failure by logging and optionally raising errors.
    # @param statuses [Array] Process statuses.
    # @param raise_on_error [Boolean] Whether to raise on error.
    # @param log_level [String] Log level for errors.
    # @param commands [Array] Commands that failed (default: []).
    # @return [String] Empty output string.
    def handle_pipeline_failure(statuses, raise_on_error, log_level, commands = [])
      @error = statuses.each_with_index.map do |s, i|
        "#{commands[i]&.join(" ") || "command #{i + 1}"}: #{s.value}"
      end.join("; ")
      error_message = "Pipeline failed: #{@error || "unknown error"}"
      raise CliError, error_message, @output if raise_on_error

      logger&.public_send(log_level, error_message)
      empty_output
    end

    # Handles pipeline errors from exceptions.
    # @param message [String] Error message.
    # @param raise_on_error [Boolean] Whether to raise on error.
    # @param log_level [String] Log level for errors.
    # @return [String] Empty output string.
    def handle_pipeline_error(message, raise_on_error, log_level)
      @error = "Pipeline failed: #{message}"
      logger&.public_send(log_level, @error) unless raise_on_error
      raise CliError, @error, @output if raise_on_error

      empty_output
    end

    # Extracts and validates options for the run method.
    # @param options [Hash] Raw options hash.
    # @return [Hash] Processed configuration.
    def extract_run_options(options)
      {
        raise_on_error: options.fetch(:raise_on_error, true),
        log_level: options.fetch(:log_level, "debug"),
        log_return: options.fetch(:log_return, false),
        timeout: options[:timeout],
        opts: options.except(:raise_on_error, :log_level, :log_return, :timeout)
      }
    end

    # Executes a command with or without timeout.
    # @param cmd [Array<String>] Normalized command.
    # @param config [Hash] Configuration options.
    def execute_command(cmd, config)
      if config[:timeout]
        execute_with_timeout(cmd, config[:timeout], config[:opts])
      else
        @output, @error, @status = Open3.capture3(env, *cmd, **config[:opts])
      end
    end

    # Validates command execution result.
    # @param raise_on_error [Boolean] Whether to raise on error.
    def validate_command_result(raise_on_error)
      return unless raise_on_error && !status.success?

      raise CliError, "Command failed: #{@error}", @output
    end

    # Executes a command and tracks its PID.
    # @param cmd [Array<String>] Command to execute.
    # @param opts [Hash] Options for Open3.popen3.
    # @return [Integer] Process ID.
    def execute_command_with_tracking(cmd, opts)
      Open3.popen3(env, *cmd, **opts) do |stdin, stdout, stderr, wait_thr|
        pid = wait_thr.pid
        @running_processes << pid
        stdin.close
        @output = stdout.read
        @error = stderr.read
        @status = wait_thr.value
        pid
      end
    end

    # Handles timeout for a command execution.
    # @param pid [Integer, nil] Process ID to kill.
    # @param timeout_seconds [Numeric] Timeout duration.
    def handle_command_timeout(pid, timeout_seconds)
      kill_process_on_timeout(pid) if pid
      @error = "Command timed out after #{timeout_seconds} seconds"
      @status = nil
    end

    # Kills a process when timeout occurs.
    # @param pid [Integer] Process ID to kill.
    def kill_process_on_timeout(pid)
      Process.kill("TERM", pid)
      sleep(0.1)
      Process.kill("KILL", pid)
    rescue Errno::ESRCH
      # Process already terminated
    rescue StandardError
      # Ignore other errors during cleanup
    end

    # Executes a pipeline and tracks PIDs.
    # @param cmds [Array<Array<String>>] Commands to execute.
    # @param raise_on_error [Boolean] Whether to raise on error.
    # @param log_level [String] Log level.
    # @param opts [Hash] Options for Open3.pipeline_r.
    # @return [String] Pipeline output.
    def execute_pipeline_with_tracking(cmds, raise_on_error, log_level, opts)
      stdout, statuses = Open3.pipeline_r(*cmds.map { |c| [env, *c] }, **opts)
      pids = statuses.map(&:pid)
      @running_processes.concat(pids)
      result = process_pipeline_result(stdout, statuses, raise_on_error, log_level, cmds)
      # Store PIDs for cleanup in the calling method
      @last_pipeline_pids = pids
      result
    end

    # Handles timeout for pipeline execution.
    # @param pids [Array<Integer>] Process IDs to clean up.
    # @param timeout_seconds [Numeric] Timeout duration.
    def handle_pipeline_timeout(pids, timeout_seconds)
      cleanup_pipeline_processes(pids)
      @error = "Pipeline timed out after #{timeout_seconds} seconds"
      @status = nil
    end

    # Cleans up pipeline processes on timeout.
    # @param pids [Array<Integer>] Process IDs to kill.
    def cleanup_pipeline_processes(pids)
      pids.each do |pid|
        Process.kill("TERM", pid)
        sleep(0.1)
        Process.kill("KILL", pid)
      rescue Errno::ESRCH
        # Process already terminated
      rescue StandardError
        # Ignore other errors during cleanup
      end
    end

    # Executes a command with timeout support.
    # @param cmd [Array<String>] Normalized command array.
    # @param timeout_seconds [Numeric] Timeout in seconds.
    # @param opts [Hash] Additional options for Open3.capture3.
    def execute_with_timeout(cmd, timeout_seconds, opts)
      pid = nil
      begin
        Timeout.timeout(timeout_seconds) do
          pid = execute_command_with_tracking(cmd, opts)
        end
      rescue Timeout::Error
        handle_command_timeout(pid, timeout_seconds)
        raise
      ensure
        @running_processes.delete(pid) if pid
      end
    end

    # Executes a pipeline with timeout support.
    # @param cmds [Array<Array<String>>] Array of normalized commands.
    # @param timeout_seconds [Numeric] Timeout in seconds.
    # @param raise_on_error [Boolean] Whether to raise on error.
    # @param log_level [String] Log level for execution.
    # @param opts [Hash] Additional options.
    def execute_pipeline_with_timeout(cmds, timeout_seconds, raise_on_error, log_level, opts)
      pipeline_str = cmds.map { |c| c.join(" ") }.join(" | ")
      @last_pipeline_pids = []
      begin
        result = with_logging("Cli::pipeline [#{pipeline_str}]", level: log_level) do
          Timeout.timeout(timeout_seconds) do
            execute_pipeline_with_tracking(cmds, raise_on_error, log_level, opts)
          end
        end
        result
      rescue Timeout::Error
        handle_pipeline_timeout(@last_pipeline_pids, timeout_seconds)
        raise
      ensure
        @last_pipeline_pids.each { |pid| @running_processes.delete(pid) }
      end
    end
  end
end
