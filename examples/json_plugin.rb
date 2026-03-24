# frozen_string_literal: true

# Copyright (c) 2025, didier Belot :)

# examples/json_plugin.rb
# Demonstrates creating and using a custom JSON loader plugin with ElxApp::Config

require "elx_app"
require_relative "../lib/elx_app/plugin"
require "json"
require "fileutils"

# Define the custom JsonLoaderPlugin
module ElxApp
  class JsonLoaderPlugin < ElxApp::Plugin
    class LoaderFileNotFoundError < ElxApp::Error; end
    class LoaderKeyNotFoundError < ElxApp::Error; end

    def self.prefix
      "json:"
    end

    def self.matches?(value)
      value.is_a?(String) && value.start_with?(prefix)
    end

    def initialize(spec, config, key = nil)
      super
      @filename = spec.sub(self.class.prefix, "")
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
      target = sub_keys[0...-1].reduce(data) { |hash, k| hash[k] ||= {} }
      target[sub_keys.last] = value
      File.write(@full_path, JSON.pretty_generate(data))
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

# Example usage
def run_example
  # Create a temporary JSON file
  tmp_dir = Dir.mktmpdir
  json_file = File.join(tmp_dir, "example.json")
  initial_data = { "foo" => "bar", "nested" => { "baz" => "qux" } }
  File.write(json_file, JSON.pretty_generate(initial_data))

  # Create config with the plugin
  config = ElxApp::Config.new
  config.add_plugin(ElxApp::JsonLoaderPlugin)

  # Set up the config to use the plugin
  config.settings["test.json"] = "json:#{File.basename(json_file)}"
  config.settings["configfile"] = File.join(tmp_dir, "config.yml") # Dummy configfile for path resolution

  # Load values
  puts "Loaded foo: #{config.get("test.json.foo")}" # Should be 'bar'
  puts "Loaded nested.baz: #{config.get("test.json.nested.baz")}" # Should be 'qux'

  # Modify and write back
  config.set("test.json.foo", "updated")
  config.set("test.json.nested.baz", "modified")

  # Verify changes
  updated_data = JSON.parse(File.read(json_file))
  puts "Updated foo: #{updated_data["foo"]}" # Should be 'updated'
  puts "Updated nested.baz: #{updated_data["nested"]["baz"]}" # Should be 'modified'

  # Cleanup
  FileUtils.rm_rf(tmp_dir)
end

run_example if $PROGRAM_NAME == __FILE__
