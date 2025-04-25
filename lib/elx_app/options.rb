# frozen_string_literal: true

require "logger"
require "optparse"
require "rainbow"

require "elx_app"
require "elx_app/path_utils"

module ElxApp
  #
  # Base class for any CLI Application to manage OptParser
  #
  class Options
    include PathUtils

    attr_reader :app, :version, :usage, :banner, :output_level,
                :log, :log_file, :log_level, :default_log

    def initialize(app: nil, version: nil, usage: nil, banner: nil)
      @app          = app || File.basename($PROGRAM_NAME, File.extname($PROGRAM_NAME))
      @version      = version || "0.1.0"
      @usage        = usage || default_usage
      @banner       = banner || default_banner
      @output_level = "info"
      @log          = false
      @log_file     = nil
      @log_level    = "INFO"
      @default_log  = File.join(log_path(@app), "#{@app}.log")
    end

    def default_usage
      "Usage: #{@app} [options] [<arg>...]"
    end

    # if the @usage contains a newline, the first line is
    # used as "helpline", the rest as "usage"
    def default_banner
      helpline, usage = @usage.split("\n", 2)
      [
        Rainbow("#{@app} v.#{@version} - #{helpline}").yellow,
        usage&.chomp,
        respond_to?(:define_app_options) ? "\nOptions:" : nil
      ].compact.join("\n")
    end

    def define_options(parser)
      parser.banner = @banner
      define_app_options(parser) if respond_to?(:define_app_options)
      parser.separator "\nCommon options:"
      define_generic_options(parser)
    end

    # rubocop:disable Metrics/MethodLength, Metrics/AbcSize
    def define_generic_options(parser)
      log_default = Rainbow("Default [#{default_log}]").yellow
      verbose_or_quiet = "Cannot combine --verbose and --quiet"

      parser.on_tail("-h", "--help", "Show this help message") do
        puts parser
        help_footer if respond_to?(:help_footer)
        ElxApp.app_quit(status_code: 0)
        # exit 0
      end

      parser.on_tail("-v", "--verbose", "Show more messages") do
        raise OptionParser::InvalidOption, verbose_or_quiet if @output_level == "quiet"

        @output_level = "verbose"
      end
      parser.on_tail("-q", "--quiet", "Suppress most output") do
        raise OptionParser::InvalidOption, verbose_or_quiet if @output_level == "verbose"

        @output_level = "quiet"
      end

      parser.on_tail("--log", "Write logs to defined log-file. #{log_default}") do
        @log_file ||= @default_log
        @log = true
      end

      parser.on_tail("--log-file FILE", "Write logs to FILE. #{log_default}") do |file|
        @log_file = validate_log_file(file)
        @log = true
      end

      parser.on_tail("--log-level LEVEL", "Log level (DEBUG, INFO, WARN, ERROR, FATAL)") do |level|
        valid_levels = %w[DEBUG INFO WARN ERROR FATAL]
        unless valid_levels.include?(level.upcase)
          raise OptionParser::InvalidOption, "Invalid log level: #{level}. Must be one of #{valid_levels.join(", ")}"
        end

        @log_level = Logger.const_get(level.upcase)
        @log = true
        # ensure_logger_options
      end

      parser.on_tail("-V", "--version", "Show version") do
        puts @version
        ElxApp.app_quit(status_code: 0)
      end
    end
    # rubocop:enable Metrics/MethodLength, Metrics/AbcSize

    def error!(message)
      puts Rainbow(message).red.bright
      puts parser
      help_footer if respond_to?(:help_footer)
      ElxApp.app_quit(status_code: 1)
    end

    def validate_log_file(file)
      return file if File.writable?(file)

      unless path_writable?(File.dirname(file))
        raise OptionParser::InvalidOption, "Invalid log_file: #{file}. File or dir is not writable"
      end

      file
    end
  end
end
