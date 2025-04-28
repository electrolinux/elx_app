# frozen_string_literal: true

require "yaml"
require "elx_app/path_utils"

module ElxApp
  ##
  # Base class for any CLI Application config
  #
  class Config
    include PathUtils

    attr_reader :settings, :loaders

    FILE_LOADER_PREFIX = "file:"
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

    def self.new_from_file(path)
      new.ensure_writable_file(path)

      new.tap do |cfg|
        cfg.set("path", File.dirname(path))
        cfg.set("configfile", path)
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

    # rubocop:disable Metrics/MethodLength, Metrics/AbcSize
    def write
      raise "Config is missing a valid (writable) '#{VAR_CONFIGFILE}' entry." unless writable_configfile?

      begin
        new_settings = settings.dup
        loaders_written = {}
        @loaders.each do |key, loader|
          file_path = loader.get("path")
          unless loaders_written.key?(file_path)
            write_loader_from_key(loader, key)
            loaders_written[file_path] = loader
          end
          cfg_file = loader.get("configfile")
          value = cfg_file.gsub("#{get("path")}/", "file:")
          overwrite_loader_key_value(key, value, new_settings)
        end
        File.write(settings[VAR_CONFIGFILE], YAML.dump(new_settings))
      rescue Errno::EACCES => e
        raise "Cannot write to config file '#{settings[VAR_CONFIGFILE]}': #{e.message}"
      end
    end
    # rubocop:enable Metrics/MethodLength, Metrics/AbcSize

    def writable_configfile?
      return false unless settings.key?("configfile")

      File.writable?(settings["configfile"])
    end

    private

    def file_loader?(value)
      value.is_a?(String) && value.start_with?(FILE_LOADER_PREFIX)
    end

    def resolve_loaders(hash, prefix = "")
      hash.each do |key, value|
        full_key = prefix.empty? ? key.to_s : "#{prefix}.#{key}"
        if file_loader?(value)
          path = value.sub(FILE_LOADER_PREFIX, "")
          full_path = File.join(settings["path"] || Dir.pwd, path)
          add_loader(key, full_path, prefix)
        elsif value.is_a?(Hash)
          resolve_loaders(value, full_key)
        end
      end
    end

    def add_loader(key, full_path, prefix = "")
      unless File.exist?(full_path) && File.readable?(full_path)
        raise LoaderFileNotFoundError, "Loader file '#{full_path}' not found or unreadable"
      end

      full_key = prefix.empty? ? key.to_s : "#{prefix}.#{key}"
      loader = @loaders.key?(full_path) ? @loaders[full_path] : Config.from_file(full_path)
      # ensure loader has specified key
      raise LoaderKeyNotFoundError, "Loader file '#{full_path}' miss a '#{key}' key" unless loader.key?(key)

      # replace @settings[full_key]
      set(full_key, loader.get(key))
      # only add first loader for each full_path
      @loaders[full_key] = loader unless @loaders.key?(full_path)
    end

    def overwrite_loader_key_value(key, value, new_settings)
      keys = key.to_s.split(".")
      last = keys.pop
      hash = keys.reduce(new_settings) { |h, k| h[k] ||= {} }
      hash[last] = value
    end

    def write_loader_from_key(loader, key)
      loader.set(key.split(".").pop, get(key))
      loader.write
    end
  end
end
