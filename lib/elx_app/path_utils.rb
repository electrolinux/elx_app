# lib/elx_app/path_utils.rb
# frozen_string_literal: true

require "fileutils"

module ElxApp
  module PathUtils
    def path_readable?(path)
      raise PathDoesNotExistError, path unless Dir.exist?(path)
      raise PathNotReadableError, path unless File.readable?(path)
      path
    end

    def path_writable?(path)
      return path if Dir.exist?(path) && File.writable?(path)
      return false if path == "/"
      path_writable?(File.dirname(path))
    end

    def ensure_writable_path(path)
      raise Error, "Nil path received" if path.nil?
      FileUtils.mkdir_p(path) unless Dir.exist?(path)
      raise PathNotWritableError, path unless File.writable?(path)
      path
    end

    def ensure_readable_path(path)
      raise Error, "Nil path received" if path.nil?
      ensure_writable_path(path) unless Dir.exist?(path)
      raise PathNotReadableError, path unless File.readable?(path)
      path
    end

    def config_base_path
      if ENV["BASE_PATH"]&.nonempty? && File.readable?(ENV["BASE_PATH"])
        ENV["BASE_PATH"]
      elsif Process.uid.zero?
        "/etc/#{app_name}"
      else
        File.join(Dir.home, ".config/#{app_name}")
      end
    end

    def log_base_path
      if ENV["LOG_PATH"]&.nonempty? && File.writable?(ENV["LOG_PATH"])
        ENV["LOG_PATH"]
      elsif Process.uid.zero?
        "/var/log/#{app_name}"
      else
        File.join(Dir.home, "log/#{app_name}")
      end
    end

    private

    def app_name
      # Use module name as fallback to avoid __dir__ issues in tests
      self.class.name&.split("::")&.last&.downcase || "elx_app"
    rescue NameError
      "elx_app"
    end
  end
end
