# frozen_string_literal: true

# Copyright (c) 2025-2027, didier Belot :)

require "yaml"
require "elx_app"

module ElxApp
  ##
  # Plugin for loading configuration sections from external YAML files.
  #
  class FileLoaderPlugin < Plugin
    LoaderFileNotFoundError = ElxApp::LoaderFileNotFoundError
    LoaderKeyNotFoundError = ElxApp::LoaderKeyNotFoundError

    def self.prefix
      "file:"
    end

    def initialize(spec, config, key)
      super
      @full_path = File.join(File.dirname(@config.get("configfile")), @spec)
      validate_path
      @loader = ElxApp::Config.from_file(@full_path)
    end

    def load(full_key)
      raise InvalidKeyError, "Invalid key for loader: #{full_key}" unless full_key.start_with?(@key)

      sub_key = full_key.sub(/^#{Regexp.escape(@key)}\.?/, "")
      loader_base_key = @key.split(".").last
      target_key = [loader_base_key, sub_key].reject(&:empty?).join(".")
      if sub_key.empty?
        unless @loader.key?(target_key)
          raise LoaderKeyNotFoundError,
                "Loader file '#{@full_path}' misses a '#{target_key}' key"
        end
      else
        return nil unless @loader.key?(target_key)
      end
      @loader.get(target_key)
    end

    def write(full_key, value)
      raise InvalidKeyError, "Invalid key for loader: #{full_key}" unless full_key.start_with?(@key)

      sub_key = full_key.sub(/^#{Regexp.escape(@key)}\.?/, "")
      loader_base_key = @key.split(".").last
      target_key = [loader_base_key, sub_key].reject(&:empty?).join(".")
      @loader.set(target_key, value)
      @loader.write
    end

    def delete(full_key)
      raise InvalidKeyError, "Invalid key for loader: #{full_key}" unless full_key.start_with?(@key)

      sub_key = full_key.sub(/^#{Regexp.escape(@key)}\.?/, "")
      loader_base_key = @key.split(".").last
      target_key = [loader_base_key, sub_key].reject(&:empty?).join(".")
      @loader.delete(target_key)
      @loader.write
    end

    def replace_in_settings?
      true
    end

    def writable?
      true
    end

    def sub_config
      @loader
    end

    private

    def validate_path
      return if File.exist?(@full_path) && File.readable?(@full_path)

      raise LoaderFileNotFoundError,
            "Loader file '#{@full_path}' not found or unreadable"
    end
  end
end
