# frozen_string_literal: true

# Copyright (c) 2025-2027, didier Belot :)

require "elx_app"

module ElxApp
  ##
  # Base class for configuration plugins. Subclasses must implement the required methods.
  #
  class Plugin
    # Returns the prefix this plugin handles (e.g., 'file:').
    # @return [String]
    def self.prefix
      raise NotImplementedError, "Subclasses must define their prefix"
    end

    # Checks if this plugin can handle the given value.
    # @param value [String] The value to check.
    # @return [Boolean]
    def self.matches?(value)
      value.is_a?(String) && value.start_with?(prefix)
    end

    # Initializes the plugin with the specification and parent config.
    # @param spec [String] The prefix-stripped specification (e.g., 'path/to/file.yml').
    # @param config [Config] The parent Config instance.
    def initialize(spec, config, key = nil)
      @spec = spec
      @config = config
      @key = key
    end

    # Loads and returns the value for the given key.
    # @param key [String] The full key being loaded.
    # @return [Object]
    def load(key)
      raise NotImplementedError, "Subclasses must implement load"
    end

    # Writes the value back for the given key.
    # @param key [String] The full key being written.
    # @param value [Object] The value to write.
    # @return [void]
    def write(key, value)
      raise NotImplementedError, "Subclasses must implement write (or raise if read-only)"
    end

    # Deletes the given key from the plugin-backed source.
    # Read-only plugins must fail, mirroring the write semantics.
    # @param key [String] The full key being deleted.
    # @return [void]
    def delete(_key)
      raise Error, "#{self.class} is read-only" unless writable?

      raise NotImplementedError, "Subclasses must implement delete"
    end

    # Whether this plugin accepts writes through Config#set.
    def writable?
      false
    end

    # Optional nested configuration exposed by loader plugins.
    def sub_config
      nil
    end

    # Optional validation before loading.
    # @return [void]
    def validate
      # Optional: subclasses can implement validation logic here
    end
  end
end
