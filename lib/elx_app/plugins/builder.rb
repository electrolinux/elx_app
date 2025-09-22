# frozen_string_literal: true

require "yaml"

require "elx_app/path_utils"
require "elx_app/plugin"

module ElxApp
  ##
  # BuilderPlugin: build a config file from a glob
  #
  class BuilderPlugin < Plugin
    include PathUtils

    def self.prefix
      "builder:"
    end

    def initialize(spec, config, key)
      super
      parts = spec.split(":")
      @file = parts[0]
      @glob = parts[1] || "**/*.yml"
      @config_dir = File.dirname(config.settings["configfile"]) if config.settings["configfile"]
      raise Error, "Configfile must be defined for BuilderPlugin" unless @config_dir

      @full_path = File.join(@config_dir, @file)
    end

    def load(full_key)
      raise "Builder is leaf, no sub-keys: #{full_key}" unless full_key == @key

      ensure_writable_file(@full_path)
      files = load_files
      content = files.map { |f| YAML.load_file(f) }
      last = full_key.split(".").last
      save_config(content, last)
      # Load the built file and return the content for the key
      built_data = YAML.load_file(@full_path)
      built_data[last]
    end

    def write(_full_key, _value)
      raise Error, "BuilderPlugin is read-only"
    end

    def replace_in_settings?
      true
    end

    private

    def load_files
      glob_path = File.join(File.dirname(@full_path), @glob)
      files = Dir.glob(glob_path).reject { |file| file == @full_path }
      raise Error, "Glob [#{glob_path}] yielded no files" if files.empty?

      files
    end

    def save_config(content, name)
      settings = {
        name => content,
        "path" => File.dirname(@full_path),
        "configfile" => @full_path
      }
      yaml = YAML.dump(settings)
      header = <<~HEADER
        # Don't modify this file, it will be automatically recreated
        # from '#{@glob}'
        # (excluding '#{@file}')
      HEADER
      File.write(@full_path, "#{header}#{yaml}")
    end
  end
end
