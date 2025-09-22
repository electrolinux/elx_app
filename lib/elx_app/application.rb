# frozen_string_literal: true

require "logger"
require "optparse"
require "rainbow"
require "wisper"
require "elx_app/config"
require "elx_app/options"
require "elx_app/path_utils"
require "elx_app/prompt"

module ElxApp
  #
  # Base class for any CLI application
  #
  class Application
    include Wisper::Publisher
    include PathUtils

    attr_reader :options, :logger, :config, :opt_parser
    attr_accessor :args

    # Creates an application instance with error handling
    # @param app [Class] Application class
    # @param options [ElxApp::Options, nil] Options instance
    # @param logger [Logger, nil] Logger instance
    # @param config [ElxApp::Config, nil] Config instance
    # @param auto_start [Boolean] Whether to automatically call start (default: true)
    # @return [Application]
    def self.ensure_app(app, options: nil, logger: nil, config: nil, auto_start: true)
      app.new(options: options, logger: logger, config: config, auto_start: auto_start)
    rescue Error => e
      puts Rainbow("Error: #{e.message}").red
      ElxApp.app_quit
    end

    # @param options [ElxApp::Options, nil] Options instance
    # @param logger [Logger, nil] Logger instance
    # @param config [ElxApp::Config, nil] Config instance
    # @param auto_start [Boolean] Whether to automatically call start (default: true)
    # @raise [ArgumentError] If options or config is not of the correct type
    def initialize(options: nil, logger: nil, config: nil, auto_start: true)
      unless options.nil? || options.is_a?(BaseOptions)
        raise ArgumentError,
              "options must be an ElxApp::BaseOptions instance"
      end
      raise ArgumentError, "config must be an ElxApp::Config instance" unless config.nil? || config.is_a?(Config)

      @options = options || default_options
      @logger  = logger
      @config  = config || Config.new
      @args    = []
      start if auto_start && !ElxApp.skip_exit
    end

    def default_options
      BaseOptions.new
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
      logger&.debug("Broadcasting parsed event with args: #{@args.inspect}")
      broadcast(:parsed, self, options, @args)
      options
    rescue OptionParser::InvalidOption, ArgumentError => e
      exit_parser(@opt_parser, message: e.message, status_code: 1)
    rescue StandardError => e
      exit_parser(@opt_parser, message: e.message)
      options
    end

    # Validates the application state after parsing options
    # Configures logger and loads configuration based on options
    # @return [void]
    # @raise [ElxApp::Error] If configuration or logger setup fails
    def validate
      configure_logger if options&.respond_to?(:log) && !logger
      initialize_config if options&.respond_to?(:config) && !config_already_loaded?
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
      validate if options.is_a?(BaseOptions)
      run
    end

    # Quits the application with a status code
    # @param status_code [Integer] Exit status code
    # @raise [ExitError] Always raises to exit
    def app_quit(status_code: 0, message: nil)
      ElxApp.app_quit(status_code: status_code, message: message)
    end

    private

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
    def exit_parser(parser, message: nil, status_code: 0)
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
