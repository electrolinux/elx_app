# frozen_string_literal: true

# Copyright (c) 2021-2027, didier Belot :)

require "logger"

require "elx_app"

module ElxApp
  ##
  # Any CLI Application should be able to log
  #
  module Log
    ##
    # Executes a block with logging, if a logger is present.
    #
    # @param [String] description Description of the action being logged
    # @param [Symbol] level Logging level (default: :info)
    # @param [Boolean] log_return Whether to log the return value (default: false)
    # @param [Boolean] log_error Whether to log errors (default: true)
    # @yield The block to execute
    # @return [Object] The result of the block
    # @raise [StandardError] If no block is given or logger is invalid
    def with_logging(description, level: :info, log_return: false, log_error: true, &)
      raise StandardError, "Log::with_logging: No block given" unless block_given?

      if logger
        validate_logger
        execute_with_logging(description, level: level, log_return: log_return, log_error: log_error, &)
      else
        yield
      end
    end

    private

    # Validates that the logger responds to :add.
    #
    # @raise [StandardError] If logger is not properly initialized
    def validate_logger
      return if logger&.respond_to?(:add)

      raise StandardError, "Logger not initialized"
    end

    # Executes the block and logs start, end, and any errors.
    #
    # @param [String] description Action description
    # @param [Symbol] level Logging level
    # @param [Boolean] log_return Log return value?
    # @param [Boolean] log_error Log errors?
    # @yield The block
    # @return [Object] Block result
    def execute_with_logging(description, level:, log_return:, log_error:)
      logger.send(level, ">>> Run '#{description}'")
      start_time   = Time.now
      return_value = yield
      elapsed      = Time.now - start_time
      logger.send(level, "<<< Return #{return_value} (#{elapsed.round(3)}s)") if log_return
      return_value
    rescue SystemCallError => e
      logger.error("!!! SysCallError '#{description}' - #{e}") if log_error
      raise
    rescue StandardError => e
      logger.error("!!! Failed '#{description}' - #{e}") if log_error
      raise
    end
  end

  # Helper class to simplify console/unit tests around `Log`
  class QuickLog
    include ElxApp::Log

    attr_reader :logger

    def initialize(logger: nil, logfile: nil)
      @logger = logger || Logger.new(logfile || $stdout)
    end
  end

  # Helper class to simplify unit tests around `Log`
  class NilLog
    include ElxApp::Log

    attr_reader :logger
  end
end
