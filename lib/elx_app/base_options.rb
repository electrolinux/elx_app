# frozen_string_literal: true

# Copyright (c) 2025, didier Belot :)

require "rainbow"

require "elx_app"

module ElxApp
  ##
  # Base class for any CLI Application to manage OptParser
  #
  class BaseOptions
    include PathUtils

    attr_reader :app, :version, :usage, :banner

    def initialize(app: nil, version: nil, usage: nil, banner: nil)
      @app     = app || File.basename($PROGRAM_NAME, File.extname($PROGRAM_NAME))
      @version = version || send(:version) || ElxApp::VERSION
      @usage   = usage || default_usage
      @banner  = banner || default_banner
    end

    def default_usage
      "Usage: #{@app} [options] [<arg>...]"
    end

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
      define_help_and_version(parser)
    end

    def define_help_and_version(parser)
      parser.on_tail("-h", "--help", "Show this help message") do
        puts parser
        help_footer if respond_to?(:help_footer)
        ElxApp.app_quit(status_code: 0)
      end

      parser.on_tail("-V", "--version", "Show version") do
        puts @version
        ElxApp.app_quit(status_code: 0)
      end
    end
  end
end
