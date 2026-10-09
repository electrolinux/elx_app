# frozen_string_literal: true

# Copyright (c) 2021-2025, didier Belot :)

require "logger"
require "optparse"
require "rainbow"
require "wisper"

require "elx_app"
require "elx_app/application/output_level"

module ElxApp
  #
  # Base class for any CLI application
  #
  class Application
    include Wisper::Publisher
    include PathUtils
    include OutputLevel

    attr_reader :options, :logger, :config, :opt_parser, :output_level
    attr_accessor :args

    # Creates an application instance with error handling
    # @param app [Class] Application class
    # @param options [ElxApp::Options, nil] Options instance
    # @param logger [Logger, nil] Logger instance
    # @param config [ElxApp::Config, nil] Config instance
    # @return [Application]
    def self.ensure_app(app, options: nil, logger: nil, config: nil, argv: ARGV)
      app.new(options: options, logger: logger, config: config).tap { |instance| instance.start(argv) }
    rescue Error => e
      raise if e.is_a?(ExitError)

      puts Rainbow("Error: #{e.message}").red
      ElxApp.app_quit(status_code: 1)
    end

    # @param options [ElxApp::Options, nil] Options instance
    # @param logger [Logger, nil] Logger instance
    # @param config [ElxApp::Config, nil] Config instance
    # @raise [ArgumentError] If options or config is not of the correct type
    def initialize(options: nil, logger: nil, config: nil)
      raise ArgumentError, "options must be an ElxApp::Options instance" unless options.nil? || options.is_a?(Options)
      raise ArgumentError, "config must be an ElxApp::Config instance" unless config.nil? || config.is_a?(Config)

      @options = options || default_options
      validate_generic_groups!
      sync_output_level
      @logger  = logger
      @config  = config || Config.new
      @args    = []
    end

    # Generic option groups this application actually uses.
    # @return [Array<Symbol>]
    def use_generics
      []
    end

    def default_options
      Options.new
    end

    # Returns a Prompt instance for interactive user input
    # @return [ElxApp::Prompt]
    def prompt
      @prompt ||= Prompt.new(logger: logger)
    end

    # Parses command-line arguments and broadcasts parsed event
    # @param argv [Array<String>] Command-line arguments
    # @return [ElxApp::Options] Parsed options
    # @raise [OptionParser::InvalidOption] If an invalid option is provided
    # @raise [ElxApp::Error] If an application-specific error occurs
    def parse(argv)
      @opt_parser = OptionParser.new { |parser| parse_options(parser, argv) }
      sync_output_level
      options
    rescue OptionParser::ParseError, ArgumentError => e
      exit_parser(@opt_parser, message: e.message, status_code: 1)
    end

    # Validates the application state after parsing options
    # Configures logger and loads configuration based on options
    # @return [void]
    # @raise [ElxApp::Error] If configuration or logger setup fails
    def validate
      configure_logger if options.respond_to?(:log) && options.log && !logger
      initialize_config if options.respond_to?(:config) && options.config && !config_already_loaded?
    end

    # Runs the application (must be implemented by subclasses)
    # @raise [NotImplementedError] If not overridden
    def run
      raise NotImplementedError, "Subclasses must implement `run`"
    end

    # Starts the application by parsing arguments, validating state, and running
    # @param argv [Array<String>] Command-line arguments
    # @return [void]
    # @raise [ElxApp::Error] If parsing, validation, or running fails
    def start(argv = ARGV)
      subscribe(self) if respond_to?(:parsed)
      parse(argv)
      logger&.debug("Broadcasting parsed event with args: #{@args.inspect}")
      broadcast(:parsed, self, options, @args)
      validate if options.is_a?(Options)
      run
    end

    # Quits the application with a status code
    # @param status_code [Integer] Exit status code
    # @raise [ExitError] Always raises to exit
    def app_quit(status_code: 0, message: nil)
      ElxApp.app_quit(status_code: status_code, message: message)
    end

    private

    def validate_generic_groups!
      selected = options.generic_groups
      supported = use_generics
      validate_generic_declaration!(selected, "#{options.class}#selected_generics")
      validate_generic_declaration!(supported, "#{self.class}#use_generics")
      unused = selected - supported
      return if unused.empty?

      raise ArgumentError, "#{options.class} selects generic groups unused by #{self.class}: #{unused.inspect}"
    end

    def validate_generic_declaration!(groups, source)
      return if groups.is_a?(Array) && (groups - %i[output_level log config]).empty?

      raise ArgumentError, "#{source} must return an Array of symbols from [:output_level, :log, :config]; " \
                           "got #{groups.inspect}"
    end

    # Configures options parsing
    # @param parser [OptionParser] The option parser
    # @param argv [Array<String>] Command-line arguments
    # @return [void]
    def parse_options(parser, argv)
      options.define_options(parser)
      parser.parse!(argv)
      @args = argv
    end

    # Initializes the configuration from options.config_file
    # @return [ElxApp::Config]
    # @raise [ElxApp::Error] If configuration loading fails
    def initialize_config
      return cached_config if config_already_loaded?

      load_and_log_config
    rescue StandardError => e
      log_and_raise_error(e)
    end

    # Configures the logger based on options
    # @return [void]
    # @raise [PathNotWritableError] If the log file path is not writable
    def configure_logger
      ensure_writable_path(File.dirname(options.log_file)) if options.log_file
      @logger ||= Logger.new(options.log_file || $stderr)
      @logger.level = options.log_level
    end

    # Exits with a parser error message
    # @param parser [OptionParser] Option parser instance
    # @param message [String, nil] Error message
    # @param status_code [Integer] Exit status code (default: 0)
    # @return [void]
    def exit_parser(parser, message: nil, status_code: 1)
      puts Rainbow(message).red.bright if message
      @logger&.warn("Application quit during `parse`: #{message}") if message
      puts parser
      # Don't send the already displayed message
      ElxApp.app_quit(status_code: status_code)
    end

    # Returns the cached configuration
    # @return [ElxApp::Config]
    def cached_config
      @config
    end

    # Checks if the configuration is already loaded
    # @return [Boolean]
    def config_already_loaded?
      !options.config || !options.config_file
    end

    # Loads and logs the configuration
    # @return [ElxApp::Config]
    # @raise [ElxApp::Error] If configuration loading fails
    def load_and_log_config
      ensure_readable_path(File.dirname(options.config_file))
      @config = Config.from_file(options.config_file)
      @logger&.debug("Loaded configuration: #{@config.to_h.inspect}")
      @config
    end

    # Logs and raises an error
    # @param error [StandardError] The error to log and raise
    # @return [void]
    # @raise [ElxApp::Error]
    def log_and_raise_error(error)
      @logger&.error("Failed to load configuration: #{error.message}")
      raise Error, "Failed to load configuration: #{error.message}"
    end
  end
end
