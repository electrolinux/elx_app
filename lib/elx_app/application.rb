# frozen_string_literal: true

require "logger"
require "optparse"
require "rainbow"

require "elx_app/config"
require "elx_app/listener"
require "elx_app/options"
require "elx_app/path_utils"

module ElxApp
  ##
  # Base class for any CLI application
  #
  class Application
    extend Listener

    include PathUtils

    attr_reader :options, :logger, :config
    attr_accessor :args

    define_event "parse"

    def self.ensure_app(app, options: nil, logger: nil, config: nil)
      app.new(options: options, logger: logger, config: config)
    rescue Error => e
      puts Rainbow("Error: #{e.message}").red
      ElxApp.app_quit
    end

    def initialize(options: nil, logger: nil, config: nil)
      raise ArgumentError, "options must be an ElxApp::Options instance" unless options.nil? || options.is_a?(Options)

      @options = options || Options.new
      @logger  = logger
      @config  = config || Config.new # Default to empty config, will be updated in parse if needed
      @args    = []
    end

    def parse(argv)
      opt_parser = OptionParser.new do |parser|
        options.define_options(parser)
        parser.parse!(argv)
        @args = argv
        configure_logger if options.log
        initialize_config if options.config
      rescue StandardError => e
        exit_parser(parser, message: e.message)
      end
      call_parse_listener(options, opt_parser)
    end

    def call_parse_listener(options, opt_parser)
      @parse_listener&.call(self, options, @args)
      options
    rescue StandardError => e
      exit_parser(opt_parser, message: e.message)
      options
    end

    def run
      raise NotImplementedError, "Subclasses must implement `run`"
    end

    private

    def initialize_config
      return @config unless options.config && options.config_file

      ensure_readable_path(File.dirname(options.config_file))
      @config = Config.from_file(options.config_file)
      @logger&.debug("Loaded configuration: #{@config.to_h.inspect}")
      @config
    rescue StandardError => e
      @logger&.error("Failed to load configuration: #{e.message}")
      raise Error, "Failed to load configuration: #{e.message}"
    end

    def configure_logger
      ensure_writable_path(File.dirname(options.log_file)) if options.log_file
      @logger ||= Logger.new(options.log_file)
      @logger.level = options.log_level
    end

    def exit_parser(parser, message: nil, status_code: 0)
      puts Rainbow(message).red.bright if message
      @logger&.warn("Application quit during `parse`: #{message}") if message
      puts parser
      ElxApp.app_quit(status_code: status_code)
    end
  end
end
