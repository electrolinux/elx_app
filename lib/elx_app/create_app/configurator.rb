# frozen_string_literal: true

# Copyright (c) 2027, didier Belot :)

require "elx_app"
require_relative "metadata"
require_relative "types"

module ElxApp
  class CreateAppConfigurator < Configurator
    def initialize(config = {}, repo_mode:, default_target_path: nil)
      super(config)
      @repo_mode = repo_mode
      @default_target_path = default_target_path
    end

    def vars_and_methods
      vars = {
        "app_name" => :ask_app_name,
        "app_type" => :ask_app_type,
        "usage_line" => :ask_usage_line,
        "options_kind" => :ask_options_kind,
        "generic_groups" => :ask_generic_groups,
        "config_kind" => :ask_config_kind
      }
      if config["app_type"] == "gem"
        vars["gem_author"] = :ask_gem_author
        vars["gem_email"] = :ask_gem_email
      end
      vars["target_path"] = :ask_target_path unless @repo_mode
      vars
    end

    def configure_missing
      super
      configure_metadata
    end

    def configure
      super
      configure_metadata
    end

    def ask_app_name(default: nil)
      ask_required("Application name (e.g., my_tools):", default)
    end

    def ask_app_type(default: nil)
      default_type = default || CreateAppTypes::DEFAULT
      default_label = CreateAppTypes::CHOICES.key(default_type) ||
                      CreateAppTypes::CHOICES.key(CreateAppTypes::DEFAULT)
      label = prompt.select("Application type:", CreateAppTypes::CHOICES.keys, default: default_label)
      CreateAppTypes::CHOICES.fetch(label)
    end

    def ask_usage_line(default: nil)
      ask_required("Usage line (short description):", default)
    end

    def ask_gem_author(default: nil)
      default ||= CreateAppMetadata.git_config_value("user.name")
      ask_required("Gem author name:", default)
    end

    def ask_gem_email(default: nil)
      default ||= CreateAppMetadata.git_config_value("user.email")
      ask_required("Gem author email:", default)
    end

    def ask_options_kind(default: nil)
      choices = [
        "standard (ElxApp::Options)",
        "custom subclass"
      ]
      prompt.select("Options class type:", choices, default: default || choices.first)
    end

    def ask_generic_groups(default: nil)
      choices = {
        "output_level — Adapt output with --verbose / --quiet" => :output_level,
        "log — Write application logs" => :log,
        "config — Load application settings from YAML" => :config
      }
      defaults = choices.values.map.with_index(1) { |group, index| index if Array(default).include?(group) }.compact
      prompt.multi_select("Generic option groups (Space to select, Enter to finish):", choices, default: defaults)
    end

    def ask_config_kind(default: nil)
      choices = [
        "standard (ElxApp::Config)",
        "custom subclass"
      ]
      prompt.select("Config class type:", choices, default: default || choices.first)
    end

    def ask_target_path(default: nil)
      path = prompt.ask("Where to generate the app (will create a subfolder):",
                        default: default || @default_target_path || Dir.pwd) do |q|
        q.required(true)
      end
      path.to_s.strip
    end

    private

    def ask_required(message, default = nil)
      loop do
        value = prompt.ask(message, default: default) { |q| q.required(true) }
        return value.to_s.strip unless value.to_s.strip.empty?
      end
    end

    def configure_metadata
      if config["app_type"] == "gem"
        config["gem_author"] = ask_gem_author if value_missing?(config["gem_author"])
        config["gem_email"] = ask_gem_email if value_missing?(config["gem_email"])
      end
      configure_copyright_holder
    end

    def configure_copyright_holder
      default_name = config["app_type"] == "gem" ? config["gem_author"] : config["copyright_holder"]
      git_name = CreateAppMetadata.git_config_value("user.name") unless config["app_type"] == "gem"
      config["copyright_holder"] = CreateAppMetadata.resolve_copyright(
        config, default_name: default_name, git_name: git_name
      ) { |default| ask_required("Copyright name:", default) }
    end

    def value_missing?(value)
      value == [] ? false : super
    end
  end
end
