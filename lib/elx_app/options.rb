# lib/elx_app/options.rb
# frozen_string_literal: true

require "optparse"
require "rainbow"

module ElxApp
  class Options
    attr_accessor :app, :version, :usage, :banner, :verbose, :log_file

    def initialize(app: nil, version: nil, usage: nil, banner: nil)
      @app = app || File.basename($PROGRAM_NAME, File.extname($PROGRAM_NAME))
      @version = version || "0.1.0"
      @usage = usage || "Usage: #{@app} [options] [<arg>...]"
      @banner = banner || default_banner
      @verbose = false
      @log_file = nil
    end

    def default_banner
      [
        Rainbow("#{@app} v.#{@version}").yellow,
        @usage,
        respond_to?(:define_app_options) ? "\nOptions:" : nil
      ].compact.join("\n")
    end

    def define_options(parser)
      parser.banner = @banner
      define_app_options(parser) if respond_to?(:define_app_options)
      parser.separator "\nCommon options:"
      define_generic_options(parser)
    end

    def define_generic_options(parser)
      parser.on_tail("-h", "--help", "Show this help message") do
        puts parser
        help_footer if respond_to?(:help_footer)
        quit
      end
      parser.on_tail("-v", "--[no-]verbose", "Show more messages") { |v| @verbose = v }
      parser.on_tail("-q", "--quiet", "Suppress output") { @verbose = false }
      parser.on_tail("--log FILE", "Write logs to FILE") { |f| @log_file = f }
      parser.on_tail("-V", "--version", "Show version") { puts @version; quit }
    end

    def quit(code = 0)
      exit code unless ENV["APP_ENV"] == "test"
    end
  end
end
