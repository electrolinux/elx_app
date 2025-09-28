# frozen_string_literal: true

# Copyright (c) 2025, didier Belot :)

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
    # @raise [Error] If the path is nil, empty, or contains invalid characters
    def path_readable?(path)
      validate_path_input(path, __method__)

      begin
        normalized_path = File.expand_path(path)
        Dir.exist?(normalized_path) && File.readable?(normalized_path)
      rescue ArgumentError => e
        raise Error, "Invalid path format: #{e.message}"
      end
    end

    # Checks if a path is writable, recursively checking parent directories
    # @param path [String] The path to check
    # @param visited [Set] Internal parameter to track visited paths (prevents infinite recursion)
    # @return [Boolean] True if the path is writable, false otherwise
    # @raise [Error] If the path is nil, empty, or contains invalid characters
    # @raise [ArgumentError] If maximum recursion depth is exceeded
    def path_writable?(path, visited = Set.new)
      # Input validation
      raise Error, "Invalid path (nil) given to '#{__method__}'" if path.nil?
      raise Error, "Invalid path (empty) given to '#{__method__}'" if path.empty?
      raise Error, "Invalid path (contains null bytes) given to '#{__method__}'" if path.include?("\0")

      # Normalize the path to handle relative paths and resolve symlinks safely
      begin
        normalized_path = File.expand_path(path)
      rescue ArgumentError => e
        raise Error, "Invalid path format: #{e.message}"
      end

      # Prevent infinite recursion by tracking visited paths
      if visited.include?(normalized_path)
        raise Error, "Infinite recursion detected in path resolution for: #{normalized_path}"
      end

      # Limit recursion depth as additional safety measure
      raise Error, "Recursion depth limit exceeded while checking path: #{normalized_path}" if visited.size > 100

      visited.add(normalized_path)

      # Check if current path exists and is writable
      return true if Dir.exist?(normalized_path) && File.writable?(normalized_path)

      # Get parent directory
      parent_path = File.dirname(normalized_path)

      # Stop recursion at filesystem root or when parent equals current path
      # This handles both Unix ("/") and Windows ("C:\") root directories
      return false if parent_path == normalized_path || is_filesystem_root?(parent_path)

      # Recursively check parent directory
      path_writable?(parent_path, visited)
    end

    # Ensures a file path is writable, creating parent directories if needed
    # @param file [String] The file path to ensure
    # @return [String] The file path
    # @raise [Error] If the file path is nil, empty, or contains invalid characters
    # @raise [PathNotWritableError] If the parent directory is not writable
    def ensure_writable_file(file)
      validate_path_input(file, "file path")

      begin
        normalized_file = File.expand_path(file)
      rescue ArgumentError => e
        raise Error, "Invalid file path format: #{e.message}"
      end

      return normalized_file if File.exist?(normalized_file) && File.writable?(normalized_file)

      parent_dir = File.dirname(normalized_file)
      FileUtils.mkdir_p(parent_dir)
      raise PathNotWritableError, parent_dir unless File.writable?(parent_dir)

      normalized_file
    end

    # Ensures a path is writable, creating it if needed
    # @param path [String] The path to ensure
    # @return [String] The path
    # @raise [Error] If the path is nil, empty, or contains invalid characters
    # @raise [PathNotWritableError] If the path is not writable
    def ensure_writable_path(path)
      validate_path_input(path, __method__)

      begin
        normalized_path = File.expand_path(path)
      rescue ArgumentError => e
        raise Error, "Invalid path format: #{e.message}"
      end

      FileUtils.mkdir_p(normalized_path)
      # previous call won't raise for "/root", even if your not root !
      raise PathNotWritableError, normalized_path unless File.writable?(normalized_path)

      normalized_path
    rescue Errno::EACCES
      raise PathNotWritableError, normalized_path
    end

    # Ensures a path is readable, creating it if needed and writable
    # @param path [String] The path to ensure
    # @return [String] The path
    # @raise [Error] If the path is nil, empty, or contains invalid characters
    # @raise [PathNotReadableError] If the path is not readable
    def ensure_readable_path(path)
      validate_path_input(path, __method__)

      begin
        normalized_path = File.expand_path(path)
      rescue ArgumentError => e
        raise Error, "Invalid path format: #{e.message}"
      end

      ensure_writable_path(normalized_path) unless Dir.exist?(normalized_path)
      raise PathNotReadableError, normalized_path unless File.readable?(normalized_path)

      normalized_path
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

      path = File.join(Dir.home, ".log/#{app_name}")
      ensure_writable_path(path)
      path
    end

    private

    # Validates path input for common issues
    # @param path [String] The path to validate
    # @param context [String] The context for error messages
    # @raise [Error] If the path is invalid
    def validate_path_input(path, context = "path")
      raise Error, "Invalid #{context}: #{context} cannot be nil" if path.nil?
      raise Error, "Invalid #{context}: #{context} cannot be empty" if path.respond_to?(:empty?) && path.empty?
      raise Error, "Invalid #{context}: #{context} must be a string" unless path.is_a?(String)
      raise Error, "Invalid #{context}: #{context} cannot contain null bytes" if path.include?("\0")
    end

    # Checks if a path represents a filesystem root
    # @param path [String] The path to check
    # @return [Boolean] True if the path is a filesystem root
    def is_filesystem_root?(path)
      return true if path == "/" # Unix root
      return true if path.match?(/^[A-Za-z]:\\?$/) # Windows root (C:\ or C:)
      return true if path == "\\" # Windows UNC root

      false
    end
  end
end
