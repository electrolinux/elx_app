# frozen_string_literal: true

# Copyright (c) 2027, didier Belot :)

require_relative "types"

module ElxApp
  module CreateAppLayout
    module_function

    def build_paths(app_root, app_name, app_type = CreateAppTypes::DEFAULT)
      case app_type
      when "single_file"
        { single_file_rb: File.join(app_root, "#{app_name}.rb") }
      when "exe_lib"
        exe_lib_paths(app_root, app_name)
      when "gem"
        gem_paths(app_root, app_name)
      end
    end

    def exe_lib_paths(app_root, app_name)
      lib_dir = File.join(app_root, "lib", app_name)
      {
        app_rb: File.join(lib_dir, "app.rb"),
        options_rb: File.join(lib_dir, "options.rb"),
        config_rb: File.join(lib_dir, "config.rb"),
        exe_rb: File.join(app_root, "exe", app_name)
      }
    end

    def gem_paths(app_root, app_name)
      lib_dir = File.join(app_root, "lib", app_name)
      {
        gemfile: File.join(app_root, "Gemfile"),
        rakefile: File.join(app_root, "Rakefile"),
        gemspec: File.join(app_root, "#{app_name}.gemspec"),
        readme: File.join(app_root, "README.md"),
        license: File.join(app_root, "LICENSE.txt"),
        lib_rb: File.join(app_root, "lib", "#{app_name}.rb"),
        version_rb: File.join(lib_dir, "version.rb"),
        options_rb: File.join(lib_dir, "options.rb"),
        config_rb: File.join(lib_dir, "config.rb"),
        app_rb: File.join(lib_dir, "app.rb"),
        exe_rb: File.join(app_root, "exe", app_name)
      }
    end
  end
end
