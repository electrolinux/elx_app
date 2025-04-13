# frozen_string_literal: true

require "logger"

module ElxApp
  #
  # Helper to add log capability in a block
  #
  module LogBlock
    def with_logging(description, method = "debug", log_return: false)
      raise "LogBlock::with_logging: No block given" unless block_given?
      raise "No logger given" if @logger.nil?
      raise "Logger not initialized" unless @logger.respond_to?(:debug)

      @logger.send(method, ">>> Run '#{description}'")
      start_time = Time.now
      return_value = yield
      elapsed = Time.now - start_time
      @logger.send(method, "<<< Return #{return_value} (#{elapsed.round(3)}s)") if log_return
      return_value
    rescue SystemCallError => e
      raise "SysCallError: '#{description}' - #{e}" unless @logger.respond_to?(:error)

      @logger.error("!!! SysCallError '#{description}' - #{e}") unless @logger.nil?
      raise
    rescue StandardError => e
      raise "Failed: '#{description}' - #{e}" unless @logger.respond_to?(:error)

      @logger.error("!!! Failed '#{description}' - #{e}") unless @logger.nil?
      raise
    end
  end

  # Helper class to simplify unit tests around `log`
  class QuickLog
    include LogBlock
    attr_reader :logger

    def initialize(filename)
      @logger = filename ? Logger.new(filename) : nil
    end
  end
end
