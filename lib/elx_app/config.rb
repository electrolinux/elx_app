# frozen_string_literal: true

require "deep_merge"
require "yaml"
require "elx_app/path_utils"
require "elx_app/config_loader"
require "elx_app/config_key_navigation"

module ElxApp
  # Manages configuration for CLI applications, supporting nested keys and file-based settings.
  #
  # @example Loading a config from a YAML file
  #   config = ElxApp::Config.from_file("config.yml")
  #   config.get("foo.bar") # => "baz"
  class Config
    extend PathUtils
    include ConfigLoader
    include ConfigKeyNavigation

    attr_reader :settings, :loaders, :builders

    VAR_CONFIGFILE = "configfile"

    # Initializes a new Config instance with optional settings and app name.
    #
    # @param settings [Hash] Initial configuration settings (default: {}).
    # @param app [String] Application name (default: derived from $PROGRAM_NAME).
    # @param defaults [Hash, nil] Default settings to merge with settings.
    # @return [Config] A new Config instance.
    def initialize(settings = {}, app: nil, defaults: nil)
      @app = app || File.basename($PROGRAM_NAME, File.extname($PROGRAM_NAME))
      @settings = defaults&.deep_merge(settings) || settings
      @loaders  = {}
      @builders = {}
      resolve_loaders(@settings)
    end

    def self.from_file(cfg_file, app: nil, defaults: nil, must_exist: false)
      validate_file_access(cfg_file, must_exist)
      return new_from_file(cfg_file, app: app, defaults: defaults) unless file_accessible?(cfg_file)

      build_config_from_yaml(cfg_file, app: app, defaults: defaults)
    end

    def self.new_from_file(filename, app: nil, defaults: nil)
      ensure_writable_file(filename)
      new({}, app: app, defaults: defaults).tap do |cfg|
        cfg.set("configfile", filename)
      end
    end

    def key?(key)
      keys = key.to_s.split(".")
      current = settings
      keys.each do |k|
        if current.is_a?(Array) && k =~ /\A\d+\z/
          index = k.to_i
          return false unless index < current.length

          current = current[index]
        elsif current.is_a?(Hash)
          return false unless current.key?(k)

          current = current[k]
        else
          return false
        end
      end
      true
    end

    # Retrieves a value for a given key, with an optional default.
    #
    # @param key [String, Symbol] The key to retrieve (supports dot notation, e.g., "foo.bar").
    # @param default [Object, nil] Value to return if key is missing (default: nil).
    # @return [Object, nil] The value or default if key is missing.
    # @raise [InvalidKeyError] If the key cannot be accessed in the settings structure.
    def get(key, default = nil)
      keys = key.to_s.split(".")
      navigate_keys(keys, settings, default)
    end

    def set(key, value)
      builder = find_builder_key(key)
      raise Error, "Builder key '#{builder}' can't be modified" if builder

      keys = key.to_s.split(".")
      navigate_and_set(keys, settings, value)
    end

    def write
      raise Error, "Config is missing a valid (writable) '#{VAR_CONFIGFILE}' entry." unless writable_configfile?

      begin
        new_settings = settings.dup
        write_loaders(new_settings)
        File.write(settings[VAR_CONFIGFILE], YAML.dump(new_settings))
      rescue Errno::EACCES => e
        raise "Cannot write to config file '#{settings[VAR_CONFIGFILE]}': #{e.message}"
      end
    end

    def self.validate_file_access(cfg_file, must_exist)
      return unless must_exist && !file_accessible?(cfg_file)

      raise ConfigFileNotFoundError, "File '#{cfg_file}' not found or unreadable"
    end

    def self.file_accessible?(cfg_file)
      File.exist?(cfg_file) && File.readable?(cfg_file)
    end

    def self.build_config_from_yaml(cfg_file, app: nil, defaults: nil)
      data = load_yaml_file(cfg_file)
      data["configfile"] = cfg_file unless data.key?("configfile")
      new(data, app: app, defaults: defaults)
    rescue Psych::SyntaxError => e
      raise "Failed to parse YAML file '#{cfg_file}': #{e.message}"
    end

    def self.load_yaml_file(cfg_file)
      data = YAML.load_file(cfg_file)
      raise "Invalid YAML: must be a Hash" unless data.is_a?(Hash)

      data
    end

    private

    def writable_configfile?
      return false unless settings.key?("configfile")

      filename = settings["configfile"]

      begin
        return true if File.writable?(filename)
        return false if File.exist?(filename)
      rescue Errno::ENOENT
      end

      begin
        return true if File.writable?(File.dirname(filename))
      rescue Errno::ENOENT, Errno::ENOTDIR
      end

      false
    end

    def find_builder_key(key)
      found = false
      @builders.each_key do |bkey|
        found = bkey if key.start_with?(bkey)
        break if found
      end
      found
    end
  end
end
