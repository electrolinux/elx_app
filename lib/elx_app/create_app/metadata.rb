# frozen_string_literal: true

# Copyright (c) 2027, didier Belot :)

require "open3"

module ElxApp
  module CreateAppMetadata
    DEFAULT_COPYRIGHT_NAME = "__default__"

    module_function

    def resolve_copyright(config, default_name: nil, git_name: nil)
      return nil if config["copyright"] == false

      explicit = copyright_name(config["copyright_name"])
      return explicit if explicit

      default = copyright_name(default_name) || copyright_name(git_name)
      return default unless config["copyright"] == true && default.nil?

      copyright_name(yield(default))
    end

    def copyright_name(value)
      name = value.to_s.strip
      return nil if name.empty? || name == DEFAULT_COPYRIGHT_NAME

      name
    end

    def git_config_value(key)
      output, status = Open3.capture2("git", "config", "--get", key)
      return nil unless status.success?

      value = output.strip
      value.empty? ? nil : value
    rescue Errno::ENOENT
      nil
    end
  end
end
