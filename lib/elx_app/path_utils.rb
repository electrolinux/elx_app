# frozen_string_literal: true

require "fileutils"

require "elx_app"

module ElxApp
  ##
  # Helper module to manage paths for CLI applications (config, log)
  #
  module PathUtils
    # Checks if a path is readable
    # @param path [String] The path to check
    # @return [Boolean] True if the path is readable, false otherwise
    # @raise [Error] If the path is nil
    def path_readable?(path)
      raise Error, "Invalid path (nil) given to '#{__method__}'" if path.nil?

      Dir.exist?(path) && File.readable?(path)
    end

    # Checks if a path is writable, recursively checking parent directories
    # @param path [String] The path to check
    # @return [Boolean] True if the path is writable, false otherwise
    # @raise [Error] If the path is nil
    def path_writable?(path)
      raise Error, "Invalid path (nil) given to '#{__method__}'" if path.nil?

      return true if Dir.exist?(path) && File.writable?(path)
      return false if path == "/"

      path_writable?(File.dirname(path))
    end

    # Ensures a file path is writable, creating parent directories if needed
    # @param file [String] The file path to ensure
    # @return [String] The file path
    # @raise [Error] If the file path is nil
    # @raise [PathNotWritableError] If the parent directory is not writable
    def ensure_writable_file(file)
      raise Error, "Invalid file path (nil) given to '#{__method__}'" if file.nil?

      return file if File.exist?(file) && File.writable?(file)

      FileUtils.mkdir_p(File.dirname(file))
      raise PathNotWritableError, File.dirname(file) unless File.writable?(File.dirname(file))

      file
    end

    # Ensures a path is writable, creating it if needed
    # @param path [String] The path to ensure
    # @return [String] The path
    # @raise [Error] If the path is nil
    # @raise [PathNotWritableError] If the path is not writable
    def ensure_writable_path(path)
      raise Error, "Invalid path (nil) given to '#{__method__}'" if path.nil?

      FileUtils.mkdir_p(path)
      # previous call won't raise for "/root", even if your not root !
      raise PathNotWritableError, path unless File.writable?(path)

      path
    rescue Errno::EACCES
      raise PathNotWritableError, path
    end

    # Ensures a path is readable, creating it if needed and writable
    # @param path [String] The path to ensure
    # @return [String] The path
    # @raise [Error] If the path is nil
    # @raise [PathNotReadableError] If the path is not readable
    def ensure_readable_path(path)
      raise Error, "Invalid path (nil) given to '#{__method__}'" if path.nil?

      ensure_writable_path(path) unless Dir.exist?(path)
      raise PathNotReadableError, path unless File.readable?(path)

      path
    end

    # Checks if the BASE_PATH environment variable is set and readable
    # @return [Boolean] True if BASE_PATH is set and readable, false otherwise
    def env_base_path?
      ENV.key?("BASE_PATH") &&
        !ENV["BASE_PATH"].empty? &&
        File.readable?(ENV.fetch("BASE_PATH", nil))
    end

    # Checks if the LOG_PATH environment variable is set and writable
    # @return [Boolean] True if LOG_PATH is set and writable, false otherwise
    def env_log_path?
      ENV.key?("LOG_PATH") &&
        !ENV["LOG_PATH"].empty? &&
        File.writable?(ENV.fetch("LOG_PATH", nil))
    end

    # Determines the configuration path for the application
    # @param app_name [String] The application name
    # @return [String] The configuration path
    def config_path(app_name)
      return ENV.fetch("BASE_PATH", nil) if env_base_path?
      return "/etc/#{app_name}" if Process.uid.zero?

      File.join(Dir.home, ".config/#{app_name}")
    end

    # Determines the log path for the application
    # @param app_name [String] The application name
    # @return [String] The log path
    def log_path(app_name)
      return ENV.fetch("LOG_PATH", nil) if env_log_path?
      return "/var/log/#{app_name}" if Process.uid.zero?

      File.join(Dir.home, "log/#{app_name}")
    end
  end
end
