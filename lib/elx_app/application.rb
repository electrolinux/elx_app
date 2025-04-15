# lib/elx_app/application.rb
# frozen_string_literal: true

require "logger"
require "rainbow"

module ElxApp
  class Application
    attr_reader :options, :logger, :config, :args

    def self.ensure_app(app, options: nil, logger: nil, config: nil)
      app.new(options: options, logger: logger, config: config)
    rescue Error => e
      puts Rainbow("Error: #{e.message}").red
      exit 1 unless File.basename($PROGRAM_NAME) == "console"
    end

    def initialize(options: nil, logger: nil, config: nil)
      @options = options || Options.new
      @logger = logger || create_default_logger
      @config = config || Config.new
      @args = []
    end

    def parse(args)
      OptionParser.new do |parser|
        options.define_options(parser)
        parser.parse!(args)
        @args = args
        update_logger_level
      end
      self
    rescue StandardError => e
      puts Rainbow("Error: #{e.message}").red
      puts parser if parser
      options.quit(1)
    end

    def run
      raise NotImplementedError, "Subclasses must implement `run`"
    end

    private

    def create_default_logger
      Logger.new(options.log_file || $stdout)
    end

    def update_logger_level
      logger.level = options.verbose ? Logger::DEBUG : Logger::INFO
      logger.level = Logger::ERROR unless options.verbose
    end
  end
end
