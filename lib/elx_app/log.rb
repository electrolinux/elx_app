# frozen_string_literal: true

module ElxApp
  module Log
    def with_logging(description, level: :info)
      logger.send(level, "Starting: #{description}")
      yield
    rescue StandardError => e
      logger.error("Failed: #{description} - #{e}")
      raise
    end
  end
end
