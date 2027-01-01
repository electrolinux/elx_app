# frozen_string_literal: true

# Copyright (c) 2025-2027, didier Belot :)

# examples/json_plugin.rb
# Demonstrates creating and using a custom JSON loader plugin with ElxApp::Config

require "elx_app"
require_relative "../lib/elx_app/plugin"
require "json"
require "fileutils"

# Define the custom JsonLoaderPlugin
module ElxApp
  class JsonLoaderPlugin < ElxApp::Plugin
    class LoaderFileNotFoundError < ElxApp::PluginError; end

    def self.prefix
      "json:"
    end

    def initialize(spec, config, key = nil)
      super
      @filename = spec
      @full_path = File.expand_path(@filename, File.dirname(config.settings["configfile"] || "."))
      validate_path
    end

    def load(key)
      data = JSON.parse(File.read(@full_path))
      sub_keys = key.sub(@key, "").split(".").reject(&:empty?)
      begin
        sub_keys.reduce(data) { |hash, k| hash[k] }
      rescue StandardError
        nil
      end
    end

    def write(key, value)
      data = JSON.parse(File.read(@full_path))
      sub_keys = key.sub(@key, "").split(".").reject(&:empty?)
      raise ElxApp::InvalidKeyError, "Cannot replace the JSON document root" if sub_keys.empty?

      target = sub_keys[0...-1].reduce(data) { |hash, k| hash[k] ||= {} }
      target[sub_keys.last] = value
      File.write(@full_path, JSON.pretty_generate(data))
    end

    def writable?
      true
    end

    def replace_in_settings?
      true
    end

    private

    def validate_path
      raise LoaderFileNotFoundError, "File not found or not readable: #{@full_path}" unless File.readable?(@full_path)
    end
  end
end
