# frozen_string_literal: true

# Copyright (c) 2025, didier Belot :)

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
      if spec.include?(":")
        @file, @glob = spec.split(":", 2)
      else
        @file = nil
        @glob = spec
      end
      @config_dir = File.dirname(config.settings["configfile"]) if config.settings["configfile"]
      raise Error, "Configfile must be defined for BuilderPlugin" unless @config_dir
    end

    def load(full_key)
      raise "Builder is leaf, no sub-keys: #{full_key}" unless full_key == @key

      files = Dir.glob(File.join(@config_dir, @glob)).reject { |f| f == @config.settings["configfile"] }.sort
      raise ElxApp::Error, "Glob #{@glob} yielded no files" if files.empty?

      built = {}
      files.each do |file|
        basename = File.basename(file, File.extname(file))
        built[basename] = YAML.safe_load_file(file)
      end
      if @file
        full_path = File.join(@config_dir, @file)
        File.write(full_path, YAML.dump(built))
      end
      built
    end

    def write(_full_key, _value)
      raise Error, "BuilderPlugin is read-only"
    end

    def replace_in_settings?
      true
    end
  end
end
