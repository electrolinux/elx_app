# frozen_string_literal: true

require "yaml"

require "elx_app/path_utils"
require "elx_app/config_loader"

module ElxApp
  ##
  # Base class for any CLI Application config
  #
  class Config
    include PathUtils
    include ConfigLoader

    attr_reader :settings, :loaders, :builders

    VAR_CONFIGFILE = "configfile"

    def initialize(settings = {}, app: nil, default_settings: nil)
      @app      = app || File.basename($PROGRAM_NAME, File.extname($PROGRAM_NAME))
      @settings = default_settings&.deep_merge(settings) || settings
      @loaders  = {}
      @builders = {}
      resolve_loaders(@settings)
    end

    # Loads configuration from a YAML file.
    # @param cfg_file [String] Path to the configuration file.
    # @param must_exist [Boolean] Raise error if file is missing or unreadable (default: false).
    # @return [ElxApp::Config] Configuration object.
    # @raise [ConfigFileNotFoundError] If must_exist is true and file is missing/unreadable.
    # @raise [StandardError] If YAML parsing fails or data is invalid.
    def self.from_file(cfg_file, must_exist: false)
      validate_file_access(cfg_file, must_exist)
      return new_from_file(cfg_file) unless file_accessible?(cfg_file)

      build_config_from_yaml(cfg_file)
    end

    def self.new_from_file(filename)
      new.ensure_writable_file(filename)

      new.tap do |cfg|
        cfg.set("filename", File.dirname(filename))
        cfg.set("configfile", filename)
      end
    end

    # Checks if a key exists in the settings.
    # Supports nested keys (e.g., "foo.bar") and array indices (e.g., "foo.0.name").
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

    # Retrieves a value for a key, with an optional default if the key is missing.
    # Supports nested keys (e.g., "foo.bar") and array indices (e.g., "foo.0.name").
    def get(key, default = nil)
      keys = key.to_s.split(".")
      current = settings

      keys.each do |k|
        if current.is_a?(Array) && k =~ /\A\d+\z/
          index = k.to_i
          return default unless index < current.length

          current = current[index]
        elsif current.is_a?(Hash)
          return default unless current.key?(k)

          current = current[k]
        else
          raise InvalidKeyError, "Cannot access '#{k}' in #{current.class} at path '#{key}'"
        end
      end

      current.nil? ? default : current
    end

    # Sets a value for a key, creating nested hashes as needed.
    # Supports nested keys (e.g., "foo.bar") but does not support setting array elements directly.
    def set(key, value)
      keys = key.to_s.split(".")
      last = keys.pop
      current = settings

      keys.each do |k|
        if current.is_a?(Array) && k =~ /\A\d+\z/
          k.to_i
          raise InvalidKeyError, "Cannot set value in array at index '#{k}' in path '#{key}'"
        elsif current.is_a?(Hash)
          current = current[k] ||= {}
        else
          raise InvalidKeyError, "Cannot access '#{k}' in #{current.class} at path '#{key}'"
        end
      end

      raise InvalidKeyError, "Cannot set '#{last}' in #{current.class} at path '#{key}'" unless current.is_a?(Hash)

      current[last] = value
    end

    def write
      raise "Config is missing a valid (writable) '#{VAR_CONFIGFILE}' entry." unless writable_configfile?

      begin
        new_settings = settings.dup
        write_loaders(new_settings)
        File.write(settings[VAR_CONFIGFILE], YAML.dump(new_settings))
      rescue Errno::EACCES => e
        raise "Cannot write to config file '#{settings[VAR_CONFIGFILE]}': #{e.message}"
      end
    end

    def writable_configfile?
      return false unless settings.key?("configfile")

      File.writable?(settings["configfile"])
    end

    def self.validate_file_access(cfg_file, must_exist)
      return unless must_exist && !file_accessible?(cfg_file)

      raise ConfigFileNotFoundError, "File '#{cfg_file}' not found or unreadable"
    end

    def self.file_accessible?(cfg_file)
      File.exist?(cfg_file) && File.readable?(cfg_file)
    end

    def self.build_config_from_yaml(cfg_file)
      data = load_yaml_file(cfg_file)
      enrich_config_data(data, cfg_file)
      new(data)
    rescue Psych::SyntaxError => e
      raise "Failed to parse YAML file '#{cfg_file}': #{e.message}"
    end

    def self.load_yaml_file(cfg_file)
      data = YAML.load_file(cfg_file)
      raise "Invalid YAML: must be a Hash" unless data.is_a?(Hash)

      data
    end

    def self.enrich_config_data(data, cfg_file)
      data["path"] = File.dirname(cfg_file) unless data.key?("path")
      data["configfile"] = cfg_file unless data.key?("configfile")
    end
  end
end
