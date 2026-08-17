# frozen_string_literal: true

# Copyright (c) 2025, didier Belot :)

require "logger"
require "rainbow"

require_relative "elx_app/version"

##
# Our main namespace
#
module ElxApp
  #
  # Default ElxApp::Error
  #
  class Error < StandardError; end

  # Base class for configuration-related failures.
  class ConfigurationError < Error; end

  # Base class for configuration plugin failures.
  class PluginError < ConfigurationError; end

  # Raised when a configuration file is not found or unreadable
  class ConfigFileNotFoundError < ConfigurationError; end

  # Raised when a loader file specified in the configuration is not found or unreadable
  class LoaderFileNotFoundError < PluginError; end

  # Raised when a loader file does not contain the expected key
  class LoaderKeyNotFoundError < PluginError; end

  # Raised when a key is invalid for accessing or setting in the configuration
  class InvalidKeyError < ConfigurationError; end

  # Raised when the application needs to exit with a specific status code.
  # This exception carries exit information but doesn't immediately exit,
  # allowing proper exception handling and testing.
  class ExitError < Error
    attr_reader :status_code

    # @param status_code [Integer] The exit status code (default: 1)
    # @param message [String, nil] Exit status message
    def initialize(status_code = 1, message = nil)
      @status_code = status_code
      super(message)
    end

    # Display the error message in red if a message is present
    # @return [String, nil] The formatted message or nil
    def formatted_message
      return nil unless message
      return nil if message == self.class.name

      Rainbow(message).red.bright
    end
  end

  # Base class for path-related errors
  class PathError < Error
    attr_reader :path

    # @param path [String] The problematic path
    # @param msg [String, nil] Custom error message (optional)
    def initialize(path, msg = nil)
      @path = path
      super(msg || default_message)
    end

    # @return [String] Default error message for the path
    def default_message
      "Problem with path '#{path}'"
    end
  end

  # Raised when no files are found at the specified path
  class FileNotFoundError < PathError
    # @return [String] Default error message for file not found
    def default_message
      "No files found for '#{path}'"
    end
  end

  # Raised when given file can't be written
  class FileNotWritableError < PathError
    # @return [String] Default error message for file not found
    def default_message
      "File '#{path}' is not writable"
    end
  end

  # Raised when the specified path does not exist
  class PathDoesNotExistError < PathError
    # @return [String] Default error message for non-existent path
    def default_message
      "Path '#{path}' does not exist"
    end
  end

  # Raised when the specified path is not readable
  class PathNotReadableError < PathError
    # @return [String] Default error message for unreadable path
    def default_message
      "Path '#{path}' is not readable"
    end
  end

  # Raised when the specified path is not writable
  class PathNotWritableError < PathError
    # @return [String] Default error message for unwritable path
    def default_message
      "Path '#{path}' is not writable"
    end
  end

  # Raised when a CLI command fails
  class CliError < Error
    attr_reader :output

    # @param message [String, nil] Error message (optional)
    # @param output [String, nil] Command output (optional)
    def initialize(message = nil, output = nil)
      super(message)
      @output = output
    end
  end

  # Missing `file` command error
  class FileCommandError < Error
    def initialize(msg = "The 'file' command is required but not found")
      super
    end
  end

  # No matching text files found
  class NoTextFilesError < Error
    attr_reader :patterns

    def initialize(patterns, msg = nil)
      @patterns = patterns
      msg ||= "Patterns [#{patterns.join(",")}] don't yield any text file"
      super(msg)
    end
  end

  # No Gemfile found
  class NoGemfileError < Error; end

  # A Reader key has no corresponding file
  class ReaderFileNotFoundError < PluginError; end

  # A TextReader key has no corresponding file
  class TextReaderFileNotFoundError < Error; end

  # Create a silent logger that discards all output
  #
  # @return [Logger] A logger that outputs to /dev/null
  def self.create_silent_logger
    Logger.new(File::NULL)
  end

  # Signals the application to exit with a specific status code.
  # @param status_code [Integer] The exit status code (default: 1)
  # @param message [String, nil] Optional exit message
  # @return [void]
  # @raise [ExitError] Unless in test or console mode
  def self.app_quit(status_code: 0, message: nil)
    return quit_message(message) if skip_exit

    error = ExitError.new(status_code, message)
    warn(error.formatted_message) if error.formatted_message
    exit(error.status_code)
  end

  # Checks if the application should skip exiting (e.g., in tests or console).
  # @return [Boolean] True if exit should be skipped, false otherwise
  def self.skip_exit
    ENV["APP_ENV"] == "test" || File.basename($PROGRAM_NAME) == "console"
  end

  def self.quit_message(message = nil)
    warn(message) if message
  end

  autoload :Application, "elx_app/application"
  autoload :BuilderPlugin, "elx_app/plugins/builder"
  autoload :Cli, "elx_app/cli"
  autoload :CliHelper, "elx_app/cli_helper"
  autoload :Config, "elx_app/config"
  autoload :ConfigKeyNavigation, "elx_app/config_key_navigation"
  autoload :Configurator, "elx_app/configurator"
  autoload :Display, "elx_app/display"
  autoload :FileDataReader, "elx_app/file_data_reader"
  autoload :FileLoaderPlugin, "elx_app/plugins/file_loader"
  autoload :FileSectionUpdater, "elx_app/file_section_updater"
  autoload :Generator, "elx_app/generator"
  autoload :Log, "elx_app/log"
  autoload :Options, "elx_app/options"
  autoload :PathUtils, "elx_app/path_utils"
  autoload :Plugin, "elx_app/plugin"
  autoload :Prompt, "elx_app/prompt"
  autoload :ReaderPlugin, "elx_app/plugins/reader"
  autoload :RootUtils, "elx_app/root_utils"
  autoload :TemplateView, "elx_app/template_view"
  autoload :TextFiles, "elx_app/text_files"
  autoload :VarsLoaderPlugin, "elx_app/plugins/vars_loader"
  autoload :YamlShow, "elx_app/yaml_show"
end
