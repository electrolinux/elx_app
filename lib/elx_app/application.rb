# frozen_string_literal: true

require "logger"
require "optparse"
require "rainbow"

require "elx_app/config"
require "elx_app/listener"
require "elx_app/options"

module ElxApp
  ##
  # Base class for any CLI application
  #
  class Application
    extend Listener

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
      @logger = logger || create_default_logger
      @config = config || Config.new
      @args = []
    end

    def parse(argv)
      # The options specified on the command line will be collected in
      # *options*.
      opt_parser = OptionParser.new do |parser|
        options.define_options(parser)
        parser.parse!(argv)
        @args = argv
        update_logger
      rescue StandardError => e
        puts Rainbow(e.message).red
        puts parser
        ElxApp.app_quit
      end
      call_parse_listener(options, opt_parser)
      options
    end

    def call_parse_listener(options, opt_parser)
      begin
        @parse_listener&.call(self, options, @args)
      rescue StandardError => e
        puts Rainbow(e.message).red
        puts opt_parser
        ElxApp.app_quit
      end
      options
    end

    def run
      raise NotImplementedError, "Subclasses must implement `run`"
    end

    private

    def create_default_logger
      Logger.new(options.log_file || $stdout)
    end

    def update_logger
      logger.level = options.log_level
    end
  end
end
