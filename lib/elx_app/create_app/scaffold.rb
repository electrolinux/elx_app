# frozen_string_literal: true

# Copyright (c) 2027, didier Belot :)

require "fileutils"

require "elx_app"
require_relative "layout"
require_relative "template_data"
require_relative "types"

module ElxApp
  module CreateAppScaffold
    TEMPLATES_DIR = File.expand_path("../templates/create_app", __dir__)
    PARTIALS_DIR = File.join(TEMPLATES_DIR, "partials")

    EXE_LIB_TEMPLATES = {
      options_rb: "options.rb.mustache",
      config_rb: "config.rb.mustache",
      app_rb: "app.rb.mustache",
      exe_rb: "exe.mustache"
    }.freeze

    GEM_TEMPLATES = {
      gemfile: "gem/Gemfile.mustache",
      rakefile: "gem/Rakefile.mustache",
      gemspec: "gem/gemspec.mustache",
      readme: "gem/README.md.mustache",
      license: "gem/LICENSE.txt.mustache",
      lib_rb: "gem/lib.rb.mustache",
      version_rb: "gem/version.rb.mustache",
      options_rb: "options.rb.mustache",
      config_rb: "config.rb.mustache",
      app_rb: "app.rb.mustache",
      exe_rb: "exe.mustache"
    }.freeze

    module_function

    def camelize(str)
      str.split(/[^a-zA-Z0-9]+/).reject(&:empty?).map { |part| part[0].upcase + part[1..] }.join
    end

    def module_name_for(app_name)
      camelize(app_name)
    end

    def validate_app_type!(app_type)
      normalized = app_type.to_s
      return normalized if CreateAppTypes::VALUES.include?(normalized)

      raise Error, "Unknown application type: #{app_type}. Expected one of: #{CreateAppTypes::VALUES.join(", ")}"
    end

    def write_file(path, content)
      FileUtils.mkdir_p(File.dirname(path))
      File.write(path, content)
    end

    def render_template(template_name, data)
      template_file = File.join(TEMPLATES_DIR, template_name)
      view = ElxApp::TemplateView.new(PARTIALS_DIR)
      data.each { |key, value| view[key.to_s] = value }
      view.render(File.read(template_file)).gsub(/[ \t]+$/, "")
    end

    def options_content(mod_name, kind, groups = [])
      data = CreateAppTemplateData.build(mod_name, "app", { "options_kind" => kind, "generic_groups" => groups })
      render_template("options.rb.mustache", data)
    end

    def config_content(mod_name, kind)
      data = CreateAppTemplateData.build(mod_name, "app", { "config_kind" => kind })
      render_template("config.rb.mustache", data)
    end

    def app_content(mod_name, groups = [])
      data = CreateAppTemplateData.build(mod_name, "app", { "generic_groups" => groups })
      render_template("app.rb.mustache", data)
    end

    def exe_content(app_name, mod_name, usage_line)
      data = CreateAppTemplateData.build(mod_name, app_name, { "usage_line" => usage_line }).merge(
        "app_require" => %(require_relative "../lib/#{app_name}/app"),
        "version_constant" => "ElxApp::VERSION"
      )
      render_template("exe.mustache", data)
    end

    def build_paths(app_root, app_name, app_type = CreateAppTypes::DEFAULT)
      CreateAppLayout.build_paths(app_root, app_name, validate_app_type!(app_type))
    end

    def ensure_paths_do_not_exist!(paths)
      existing = paths.values.select { |path| File.exist?(path) }
      return if existing.empty?

      raise Error, "Refusing to overwrite existing files:\n#{existing.join("\n")}"
    end

    def exe_template_data(data, app_type)
      app_name = data["app_name"]
      module_name = data["module_name"]
      data.merge(
        "app_require" => app_type == "gem" ? %(require "#{app_name}") : %(require_relative "../lib/#{app_name}/app"),
        "version_constant" => app_type == "gem" ? "#{module_name}::VERSION" : "ElxApp::VERSION"
      )
    end

    def file_entries(paths, app_type, data)
      return [[paths.fetch(:single_file_rb), "single_file.rb.mustache", data]] if app_type == "single_file"

      templates = app_type == "gem" ? GEM_TEMPLATES : EXE_LIB_TEMPLATES
      templates.map do |key, template|
        entry_data = key == :exe_rb ? exe_template_data(data, app_type) : data
        [paths.fetch(key), template, entry_data]
      end
    end

    def write_generated_files(paths, mod_name, app_name, cfg)
      app_type = validate_app_type!(cfg["app_type"] || CreateAppTypes::DEFAULT)
      data = CreateAppTemplateData.build(mod_name, app_name, cfg)
      file_entries(paths, app_type, data).each do |path, template, entry_data|
        write_file(path, render_template(template, entry_data))
      end
    end

    def finalize_generated_files(paths)
      executable = paths[:exe_rb] || paths[:single_file_rb]
      FileUtils.chmod(0o755, executable) if executable
    end

    def generate_files(paths, mod_name, app_name, cfg)
      ensure_paths_do_not_exist!(paths)
      write_generated_files(paths, mod_name, app_name, cfg)
      finalize_generated_files(paths)
    end

    def notify_created(paths, app_type: nil, app_root: nil, app_name: nil)
      puts "Created:"
      paths.each_value { |path| puts "  #{path}" }
      return unless app_type == "gem" && app_root && app_name

      puts "", "Next steps:",
           "  cd #{app_root}",
           "  bundle install",
           "  bundle exec exe/#{app_name} --help"
    end

    def generation_base_dir(cfg, repo_mode:)
      return File.expand_path(cfg.fetch("target_path")) if cfg["target_path"] || !repo_mode

      File.join(Dir.pwd, "created_apps")
    end

    def validate_app_name!(name)
      cleaned = name.to_s.strip
      raise Error, "Application name is required" if cleaned.empty?
      raise Error, "Invalid application name: #{cleaned}" unless cleaned.match?(/\A[a-zA-Z0-9][a-zA-Z0-9_-]*\z/)

      cleaned
    end
  end
end
