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
      quit
    end

    def initialize(options: nil, logger: nil, config: nil)
      @options = options || Options.new
      @logger = logger || create_default_logger
      @config = config || Config.new
      @args = []
    end

    # rubocop:disable Metrics/MethodLength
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
        quit
      end
      call_parse_listener(options, opt_parser)
      options
    end
    # rubocop:enable Metrics/MethodLength

    def call_parse_listener(options, opt_parser)
      begin
        @parse_listener&.call(self, options, @args)
      rescue StandardError => e
        puts Rainbow(e.message).red
        puts opt_parser
        quit
      end
      options
    end

    def run
      raise NotImplementedError, "Subclasses must implement `run`"
    end

    def quit(status_code: 1)
      exit status_code unless skip_exit
    end

    def skip_exit
      ENV["APP_ENV"] == "test" || File.basename($PROGRAM_NAME) == "console"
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
