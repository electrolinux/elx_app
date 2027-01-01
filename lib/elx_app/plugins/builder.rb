# frozen_string_literal: true

# Copyright (c) 2025-2027, didier Belot :)

require "yaml"

require "elx_app"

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
      raise InvalidKeyError, "Builder is leaf, no sub-keys: #{full_key}" unless full_key == @key

      files = matching_files
      built = build_config(files)
      write_built_file(built) if @file

      built
    end

    def write(_full_key, _value)
      raise Error, "BuilderPlugin is read-only"
    end

    def replace_in_settings?
      true
    end

    private

    def matching_files
      files = Dir.glob(File.join(@config_dir, @glob))
                 .reject { |f| f == @config.settings["configfile"] }
                 .sort
      raise ElxApp::Error, "Glob #{@glob} yielded no files" if files.empty?

      files
    end

    def build_config(files)
      files.to_h do |file|
        basename = File.basename(file, File.extname(file))
        [basename, Config.load_yaml_file(file)]
      end
    end

    def write_built_file(built)
      full_path = File.join(@config_dir, @file)
      File.write(full_path, YAML.dump(built))
    end
  end
end
