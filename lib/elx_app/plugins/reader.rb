# frozen_string_literal: true

# Copyright (c) 2025-2027, didier Belot :)

require "elx_app/plugin"

module ElxApp
  ##
  # ReaderPlugin: load raw value by reading given file content
  #
  class ReaderPlugin < Plugin
    ReaderFileNotFoundError = ElxApp::ReaderFileNotFoundError

    def self.prefix
      "readfile:"
    end

    def initialize(spec, config, key)
      super
      @filename = spec
    end

    def load(full_key)
      raise InvalidKeyError, "Reader is leaf, no sub-keys: #{full_key}" unless full_key == @key

      validate
      File.read(@filename).chomp
    end

    def write(_full_key, _value)
      raise Error, "ReaderPlugin is read-only"
    end

    def replace_in_settings?
      false
    end

    private

    def validate
      return if File.exist?(@filename) && File.readable?(@filename)

      raise ReaderFileNotFoundError,
            "Reader file '#{@filename}' not found or unreadable"
    end
  end
end
