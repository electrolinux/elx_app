# frozen_string_literal: true

require "logger"
require "optparse"
require "rainbow"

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
      @app = app || File.basename($PROGRAM_NAME, File.extname($PROGRAM_NAME))
      @version = version || "0.1.0"
      @usage = usage || default_usage
      @banner = banner || default_banner
      @output_level = "info"
      @log = false
      @log_file = nil
      @log_level = "info"
      @default_log = File.join(log_path(@app), "#{@app}.log")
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
      parser.on_tail("-h", "--help", "Show this help message") do
        puts parser
        help_footer if respond_to?(:help_footer)
        quit
      end
      log_default = Rainbow("Default [#{default_log}]").yellow
      parser.on_tail("-v", "--verbose", "Show more messages") { @output_level = "verbose" }
      parser.on_tail("-q", "--quiet", "Suppress most output") { @output_level = "quiet" }
      parser.on_tail("--log [FILE]", "Write logs to FILE. #{log_default}") do |file|
        @log_file = file || @default_log
        @log = true
      end
      parser.on("--log-level LEVEL", %w[DEBUG INFO WARN ERROR FATAL], "Log level") do |level|
        @log_level = Logger.const_get(level)
      end
      parser.on_tail("-V", "--version", "Show version") do
        puts @version
        quit
      end
    end
    # rubocop:enable Metrics/MethodLength, Metrics/AbcSize

    def quit(status_code = 0)
      exit status_code unless skip_exit
    end

    def skip_exit
      ENV["APP_ENV"] == "test" || File.basename($PROGRAM_NAME) == "console"
    end
  end
end
