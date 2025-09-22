# frozen_string_literal: true

require "rainbow"
require "yaml"

require "elx_app"
require "elx_app/config_builder"

module ElxApp
  ##
  # Module to load configuration parts:
  #  - from other files
  #  - by interpolation
  #
  module ConfigLoader
    include Structs

    FILE_LOADER_PREFIX  = "file:"
    FILE_BUILDER_PREFIX = "builder:"
    FILE_READER_PREFIX  = "readfile:"
    # TEXT_READER_PREFIX  = "readtext:"
    VARS_LOADER_PREFIX  = "vars:"

    # Ensures required attributes are initialized when included
    def self.included(base)
      base.class_eval do
        # @raise [Error] If required attributes are missing
        def initialize(*)
          super
          raise Error, "Missing @loaders initialization!" unless defined?(@loaders)
          raise Error, "Missing @builders initialization!" unless defined?(@builders)
          raise Error, "Missing @readers initialization!" unless defined?(@readers)
          raise Error, "Missing @vars_loaders initialization!" unless defined?(@vars_loaders)
          raise Error, "Missing @settings initialization!" unless defined?(@settings)
        end
      end
    end

    # Checks if a value is a file loader reference
    # @param value [String] The value to check
    # @return [Boolean] True if the value starts with FILE_LOADER_PREFIX
    def file_loader?(value)
      value.is_a?(String) && value.start_with?(FILE_LOADER_PREFIX)
    end

    # Checks if a value is a file builder reference
    # @param value [String] The value to check
    # @return [Boolean] True if the value starts with FILE_BUILDER_PREFIX
    def file_builder?(value)
      value.is_a?(String) && value.start_with?(FILE_BUILDER_PREFIX)
    end

    # Checks if a value is a file reader reference
    # @param value [String] The value to check
    # @return [Boolean] True if the value starts with FILE_READER_PREFIX
    def file_reader?(value)
      value.is_a?(String) && value.start_with?(FILE_READER_PREFIX)
    end

    # Checks if a value is a vars loader reference
    # @param value [String] The value to check
    # @return [Boolean] True if the value starts with VARS_LOADER_PREFIX
    def vars_loader?(value)
      value.is_a?(String) && value.start_with?(VARS_LOADER_PREFIX)
    end

    # Checks if a value is a file loader or builder reference
    # @param value [String] The value to check
    # @return [Boolean] True if the value is a loader or builder reference
    def loader_or_builder?(value)
      file_loader?(value) || file_builder?(value)
    end

    # Resolves loaders and builders in a configuration hash
    # @param hash [Hash] The configuration hash to process
    # @param prefix [String] The key prefix for nested keys (default: "")
    # @return [void]
    # @raise [Error] If configfile is not defined in settings when loaders are needed
    def resolve_loaders(hash, prefix = "")
      hash.each do |key, value|
        full_key = prefix.empty? ? key.to_s : "#{prefix}.#{key}"
        if loader_or_builder?(value)
          # Require configfile to be present when we need to add loaders
          raise Error, "settings['configfile'] must be defined when using loaders" unless settings["configfile"]

          # Always derive path from configfile location
          config_dir = File.dirname(settings["configfile"])

          if file_builder?(value)
            add_loader_from_builder(key, value, prefix, config_dir)
          else
            path = value.sub(FILE_LOADER_PREFIX, "")
            full_path = File.join(config_dir, path)
            add_loader(key, full_path, prefix)
          end
        elsif file_reader?(value)
          path = value.sub(FILE_READER_PREFIX, "")
          add_reader(key, path, prefix)
        elsif vars_loader?(value)
          string_value = value.sub(VARS_LOADER_PREFIX, "")
          add_var_loader(key, string_value, prefix)
        elsif value.is_a?(Hash)
          resolve_loaders(value, full_key)
        end
      end
    end

    # Adds a loader for a configuration key
    # @param key [String] The configuration key
    # @param full_path [String] The full path to the loader file
    # @param prefix [String] The key prefix (default: "")
    # @raise [LoaderFileNotFoundError] If the loader file is not found or unreadable
    # @raise [LoaderKeyNotFoundError] If the loader file does not contain the expected key
    def add_loader(key, full_path, prefix = "")
      unless File.exist?(full_path) && File.readable?(full_path)
        raise LoaderFileNotFoundError, "Loader file '#{full_path}' not found or unreadable"
      end

      full_key = prefix.empty? ? key.to_s : "#{prefix}.#{key}"
      loader = @loaders.key?(full_key) ? @loaders[full_key] : Config.from_file(full_path)
      # ensure loader has specified key
      raise LoaderKeyNotFoundError, "Loader file '#{full_path}' miss a '#{key}' key" unless loader.key?(key)

      # replace @settings[full_key]
      set(full_key, loader.get(key))

      @loaders[full_key] = loader unless @loaders.key?(full_key)
    end

    # Adds a loader from a builder specification
    # @param key [String] The configuration key
    # @param value [String] The builder specification (e.g., "builder:sites.yml:sites/*.yml")
    # @param prefix [String] The key prefix (default: "")
    # @param config_dir [String] The directory where the config file is located
    # @return [void]
    def add_loader_from_builder(key, value, prefix = "", config_dir = nil)
      specs = value.sub(FILE_BUILDER_PREFIX, "")
      file, glob = specs.split(":")
      glob ||= "**/*.yml"
      full_key = prefix.empty? ? key.to_s : "#{prefix}.#{key}"

      # Use config_dir if provided, otherwise fall back to old behavior for backward compatibility
      base_dir = config_dir || settings["path"] || Dir.pwd
      full_path = File.join(base_dir, file)

      ConfigBuilder.new(name: full_key, filename: full_path, glob: glob)
      add_loader(key, full_path, prefix)
      return if @builders.key?(full_key)

      @builders[full_key] = {
        loader: loaders[full_key],
        builder: { file: file, glob: glob }
      }
    end

    # Adds a reader for a configuration key
    # @param key [String] The configuration key
    # @param full_path [String] The full path to the reader file
    # @param prefix [String] The key prefix (default: "")
    # @raise [ReaderFileNotFoundError] If the reader file is not found or unreadable
    def add_reader(key, full_path, prefix = "")
      full_key = prefix.empty? ? key.to_s : "#{prefix}.#{key}"
      reader = @readers.key?(full_key) ? @readers[full_key] : Reader.new(full_key, full_path)
      # replace @settings[full_key]
      set(full_key, reader.value)

      @readers[full_key] = reader unless @readers.key?(full_key)
    end

    # Adds a var loader for a configuration key
    # @param key [String] The configuration key
    # @param value [String] The value with vars (to be interpolated)
    # @param prefix [String] The key prefix (default: "")
    # @raise [ConfigVarNotFoundError] If values can't be interpolated
    def add_var_loader(key, value, prefix = "")
      full_key = prefix.empty? ? key.to_s : "#{prefix}.#{key}"
      var_loader = @vars_loaders.key?(full_key) ? @vars_loaders[full_key] : VarLoader.new(full_key, value, self)
      # replace @settings[full_key]
      set(full_key, var_loader.value)

      @vars_loaders[full_key] = var_loader unless @vars_loaders.key?(full_key)
    end

    # Writes loaders back to their respective files
    # @param new_settings [Hash] The settings to write
    # @return [void]
    def write_loaders(new_settings)
      loaders_written = {}
      @loaders.each do |full_key, loader|
        if @builders.key?(full_key)
          overwrite_builder_key_value(full_key, loader, new_settings)
          next
        end
        file_path = loader.get("configfile")
        unless loaders_written.key?(file_path)
          write_loader_from_key(loader, full_key)
          loaders_written[file_path] = loader
        end
        overwrite_loader_key_value(full_key, loader, new_settings)
      end
      write_vars_loaders(new_settings)
    end

    # Writes readers keys back to their original value
    # @param new_settings [Hash] The settings to write
    # @return [void]
    def write_readers(new_settings)
      @readers.each do |full_key, reader|
        overwrite_reader_key_value(full_key, reader, new_settings)
      end
    end

    # Writes vars_loaders keys back to their original value
    # @param new_settings [Hash] The settings to write
    # @return [void]
    def write_vars_loaders(new_settings)
      @vars_loaders.each do |full_key, var_loader|
        overwrite_vars_loader_key_value(full_key, var_loader, new_settings)
      end
    end

    # Overwrites a loader key value in the settings
    # @param full_key [String] The full configuration key
    # @param loader [String] The loader configuration
    # @param new_settings [Hash] The settings to update
    # @return [void]
    #
    # Note: the path value for the loader is relative to
    # the configfile dirname
    def overwrite_loader_key_value(full_key, loader, new_settings)
      loader_file = loader.get("configfile")
      cfg_path    = File.dirname(get("configfile"))
      value_file  = loader_file.gsub("#{cfg_path}/", "file:")
      update_loader_key(full_key, value_file, new_settings)
    end

    # Overwrites a builder key value in the settings
    # @param full_key [String] The full configuration key
    # @param loader [String] The builder configuration
    # @param new_settings [Hash] The settings to update
    # @return [void]
    # @raise [Error] if full_key is not a builder key
    def overwrite_builder_key_value(full_key, _loader, new_settings)
      raise Error, "Not a builder key: #{full_key}" unless @builders.key?(full_key)

      builder = @builders[full_key]
      params  = builder[:builder]
      file    = params[:file]
      glob    = params[:glob]
      value   = "builder:#{file}:#{glob}"

      new_settings[full_key] = value
    end

    # Updates a loader key in the settings
    # @param full_key [String] The full configuration key
    # @param value [String] The value to set
    # @param new_settings [Hash] The settings to update
    # @return [void]
    def update_loader_key(full_key, value, new_settings)
      keys = full_key.to_s.split(".")
      last = keys.pop
      hash = keys.reduce(new_settings) { |h, k| h[k] ||= {} }
      hash[last] = value
    end

    # Writes a loader from a key back to its file
    # @param loader [Config] The loader configuration
    # @param key [String] The configuration key
    # @return [void]
    # @raise [Error] if key is a builder key
    def write_loader_from_key(loader, key)
      raise Error, "Not allowed for builder key: #{key}" if @builders.key?(key)

      loader.set(key.split(".").pop, get(key))
      loader.write
    end

    # Overwrites a reader key value in the settings
    # @param full_key [String] The full configuration key
    # @param reader [String] The reader configuration
    # @param new_settings [Hash] The settings to update
    # @return [void]
    def overwrite_reader_key_value(full_key, reader, new_settings)
      value_file  = "#{FILE_READER_PREFIX}#{reader.filename}"
      update_loader_key(full_key, value_file, new_settings)
    end

    # Overwrites a var loader key value in the settings
    # @param full_key [String] The full configuration key
    # @param loader [String] The reader configuration
    # @param new_settings [Hash] The settings to update
    # @return [void]
    def overwrite_vars_loader_key_value(full_key, loader, new_settings)
      value = "#{VARS_LOADER_PREFIX}#{loader.initial_value}"
      update_loader_key(full_key, value, new_settings)
    end
  end
end
