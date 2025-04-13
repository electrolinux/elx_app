# frozen_string_literal: true

require "fileutils"

require "elx_app"

module ElxApp
  # Some readable? writable? methods
  module PathUtils
    attr_reader :log_path, :config_path

    def path_readable?(path)
      raise PathDoesNotExistError, path unless Dir.exist? path

      raise PathNotReadableError, path unless File.readable? path

      path
    end

    def path_writable?(path)
      return path if Dir.exist?(path) && File.writable?(path)

      return false if path == "/"

      path_writable?(File.dirname(path))
    end

    def file_writable?(filename)
      return filename if File.writable?(filename)

      return false unless path_writable? File.dirname(filename)

      filename
    end

    def ensure_writable_path(path)
      raise Error, "Nil path received for ensure_writable_path" if path.nil?

      unless Dir.exist?(path)
        begin
          FileUtils.mkdir_p(path)
        rescue SystemCallError
          raise CantCreatePathError, path
        end
      end
      raise PathNotWritableError, path unless File.writable?(path)

      path
    end

    def ensure_readable_path(path)
      raise Error, "Nil path received for ensure_readable_path" if path.nil?

      ensure_writable_path(path) unless Dir.exist?(path)
      raise PathNotReadableError, path unless File.readable?(path)

      path
    end

    def ensure_writable_file(filename)
      return filename if File.writable?(filename)

      path = File.dirname(filename)
      filename if ensure_writable_path(path)
    end

    def root?
      Process.uid.zero?
    end

    def env_path?
      ENV.keys.include?("BASE_PATH") &&
        !ENV["BASE_PATH"].empty? &&
        File.readable?(ENV.fetch("BASE_PATH", nil))
    end

    def env_path
      ENV.fetch("BASE_PATH", nil) if env_path?
    end

    def env_log_path?
      ENV.keys.include?("LOG_PATH") &&
        !ENV["LOG_PATH"].empty? &&
        File.writable?(ENV.fetch("LOG_PATH", nil))
    end

    def env_log_path
      ENV.fetch("LOG_PATH", nil) if env_log_path?
    end

    # by convention, this lib script is lib/<app_name>/pathutils.rb
    def find_app_name
      app_name
    rescue NameError
      File.basename(__dir__)
    end

    def config_base_path
      return env_path if env_path?

      return "/etc/#{find_app_name}" if root?

      File.join(Dir.home, ".config/#{find_app_name}")
    end

    def log_base_path
      return env_log_path if env_log_path?

      return "/var/log/#{find_app_name}" if root?

      return File.join(env_path, "log") if env_path?

      File.join(Dir.home, "log/#{find_app_name}")
    end

    def configure_config_path
      @config_path = ensure_readable_path config_base_path
    end

    def configure_log_path
      @log_path = ensure_writable_path log_base_path
    end
  end
end
