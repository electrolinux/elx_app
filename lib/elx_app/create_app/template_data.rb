# frozen_string_literal: true

# Copyright (c) 2027, didier Belot :)

module ElxApp
  module CreateAppTemplateData
    module_function

    def build(mod_name, app_name, cfg)
      groups = Array(cfg.fetch("generic_groups", []))
      common_data(mod_name, app_name, cfg)
        .merge(generic_data(groups))
        .merge(option_data(cfg, groups))
        .merge(gem_data(cfg))
    end

    def common_data(mod_name, app_name, cfg)
      usage_line = cfg["usage_line"].to_s
      copyright_holder = (cfg.key?("copyright_holder") ? cfg["copyright_holder"] : cfg["gem_author"]).to_s.strip
      {
        "app_name" => app_name,
        "module_name" => mod_name,
        "usage_literal" => ruby_string_literal(usage_line),
        "description_literal" => ruby_string_literal("#{usage_line} (built with ElxApp)"),
        "usage_text" => usage_line,
        "greeting_literal" => ruby_string_literal("Hello from #{mod_name}!"),
        "details_literal" => ruby_string_literal("Additional details from #{mod_name}."),
        "app_name_literal" => ruby_string_literal(app_name),
        "has_copyright" => !copyright_holder.empty?,
        "copyright_holder" => copyright_holder,
        "year" => Time.now.year
      }
    end

    def generic_data(groups)
      {
        "generic_groups_literal" => groups.inspect,
        "has_generics" => !groups.empty?,
        "has_output_level" => groups.include?(:output_level),
        "has_log" => groups.include?(:log),
        "has_config" => groups.include?(:config)
      }
    end

    def option_data(cfg, groups)
      {
        "options_alias" => cfg["options_kind"] != "custom subclass" && groups.empty?,
        "options_custom" => cfg["options_kind"] == "custom subclass",
        "config_custom" => cfg["config_kind"] == "custom subclass"
      }
    end

    def gem_data(cfg)
      gem_author = cfg["gem_author"] || "Your Name"
      gem_email = cfg["gem_email"] || "you@example.com"
      {
        "gem_author" => gem_author,
        "gem_email" => gem_email,
        "gem_author_literal" => ruby_string_literal(gem_author),
        "gem_email_literal" => ruby_string_literal(gem_email)
      }
    end

    def ruby_string_literal(value)
      value.to_s.dump
    end
  end
end
