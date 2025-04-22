# frozen_string_literal: true

require "logger"

require "elx_app"

module ElxApp
  #
  # Any CLI Application should be able to log
  #
  module Log
    # rubocop:disable Metrics/MethodLength, Metrics/AbcSize
    def with_logging(description, level: :info, log_return: false)
      raise "Log::with_logging: No block given" unless block_given?
      raise "Logger not initialized" unless logger.respond_to?(:add)

      logger.send(level, ">>> Run '#{description}'")
      start_time = Time.now
      return_value = yield
      elapsed = Time.now - start_time
      logger.send(level, "<<< Return #{return_value} (#{elapsed.round(3)}s)") if log_return
      return_value
    rescue SystemCallError => e
      logger.error("!!! SysCallError '#{description}' - #{e}")
      raise
    rescue StandardError => e
      logger.error("!!! Failed '#{description}' - #{e}")
      raise
    end
    # rubocop:enable Metrics/MethodLength, Metrics/AbcSize
  end
end

# Helper class to simplify unit tests around `log`
class QuickLog
  include ElxApp::Log
  attr_reader :logger

  def initialize(logger: nil, logfile: nil)
    @logger = logger || Logger.new(logfile || $stdout)
  end
end
