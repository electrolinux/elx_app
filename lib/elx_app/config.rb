# frozen_string_literal: true

require "yaml"

require "elx_app/pathutils"
require "elx_app/simple_config"

module ElxApp
  #
  # Extends SimpleConfig to manage improved configuration files
  #
  class Config < SimpleConfig
    class << self
      include PathUtils
    end

    attr_reader :loaders

    FILE_LOADER_PREFIX = "file:".freeze

    def initialize(settings = {}, app: nil)
      super
      @loaders = {}
      resolve_loaders(@settings)
    end

    def loader(option)
      loader = loader_for(option)
      return loader if loader

      self
    end

    def key?(option)
      loader = loader_for(option)
      return loader.key?(option) if loader

      super
    end

    def get(option, default = nil)
      loader = loader_for(option)
      return loader.get(option, default) if loader

      super
    end

    def set(option, value)
      loader = loader_for(option)
      return loader.set(option, value) if loader

      super
    end

    private

    def file_loader?(value)
      value.is_a?(String) && value.start_with?(FILE_LOADER_PREFIX)
    end

    def loader_for(option)
      key, rest = option.split(".", 2)
      @loaders[key] if @loaders.key?(key)
    end

    def resolve_loaders(hash, prefix = "")
      hash.each do |key, value|
        full_key = prefix.empty? ? key.to_s : "#{prefix}.#{key}"
        if file_loader?(value)
          path = value.sub(FILE_LOADER_PREFIX, "")
          full_path = File.join(settings["path"] || Dir.pwd, path)
          @loaders[full_key] = SimpleConfig.from_file(full_path)
        elsif value.is_a?(Hash)
          resolve_loaders(value, full_key)
        end
      end
    end
  end
end