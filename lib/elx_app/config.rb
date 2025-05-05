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
      resolve_loaders(@settings)
    end

    def self.from_file(cfg_file)
      return new_from_file(cfg_file) unless File.exist?(cfg_file) && File.readable?(cfg_file)

      begin
        data = YAML.load_file(cfg_file)
        raise "Invalid YAML: must be a Hash" unless data.is_a?(Hash)

        new(data).tap do |cfg|
          cfg.set("path", File.dirname(cfg_file)) unless cfg.key?("path")
          cfg.set("configfile", cfg_file) unless cfg.key?("configfile")
        end
      rescue Psych::SyntaxError => e
        raise "Failed to parse YAML file '#{cfg_file}': #{e.message}"
      end
    end

    def self.new_from_file(filename)
      new.ensure_writable_file(filename)

      new.tap do |cfg|
        cfg.set("filename", File.dirname(filename))
        cfg.set("configfile", filename)
      end
    end

    def key?(key)
      keys  = key.to_s.split(".")
      value = keys.reduce(settings) { |h, k| h&.dig(k) } || false
      !!value
    end

    def get(key, default = nil)
      keys = key.to_s.split(".")
      keys.reduce(settings) { |h, k| h&.dig(k) } || default
    end

    def set(key, value)
      keys = key.to_s.split(".")
      last = keys.pop
      hash = keys.reduce(settings) { |h, k| h[k] ||= {} }
      hash[last] = value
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
  end
end
