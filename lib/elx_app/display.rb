# frozen_string_literal: true

require "rainbow"

require "elx_app"

module ElxApp
  ##
  # Verbosity helper (modeled upon Logger::Severity)
  #
  module Verbosity
    DEBUG   = 0
    VERBOSE = 1
    INFO    = 2
    QUIET   = 3

    LEVELS = {
      "debug" => DEBUG,
      "verbose" => VERBOSE,
      "info" => INFO,
      "quiet" => QUIET
    }.freeze
    private_constant :LEVELS

    def coerce(level)
      if level.is_a?(Integer)
        level
      else
        key = level.to_s.downcase
        LEVELS[key] || raise(ArgumentError, "Invalid level level: #{level}")
      end
    end
  end

  ##
  # Display helper class for any CLI Application
  #
  class Display
    include Verbosity

    attr_reader :level, :rbw

    COLORS = %w[cyan yellow green ivory].freeze

    def initialize(level: INFO)
      @level = coerce(level)
      @rbw   = Rainbow.new
    end

    def level=(verbosity)
      @level = coerce(verbosity)
    end

    def output(verbosity, message = nil, color: false)
      return if verbosity < @level

      message = yield if message.nil? && block_given?
      display_message(verbosity, message, color: color)
    end

    def display_message(verbosity, message, color: false)
      return puts message unless color
      return puts message if message.match?(/^\e\[[\d;]*[a-zA-Z]/)

      puts rbw.wrap(message).send(COLORS[verbosity])
    end

    def quiet(message = nil, color: false, &)
      output(QUIET, message, color: color, &)
    end

    def info(message = nil, color: false, &)
      output(INFO, message, color: color, &)
    end

    def verbose(message = nil, color: false, &)
      output(VERBOSE, message, color: color, &)
    end

    def debug(message = nil, color: false, &)
      output(DEBUG, message, color: color, &)
    end
  end
end
