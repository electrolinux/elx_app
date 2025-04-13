# frozen_string_literal: true

# External gems
require "fileutils"
require "mustache"

module ElxApp
  module Commands
    # Command to initialize a new CLI application
    module Init
      def self.included(base)
        base.class_eval do
          desc "init APP_NAME", "Initialize a new CLI application"
          def init(app_name)
            with_logging("Initializing new CLI app '#{app_name}'", "info") do
              # Determine the context (local dev, global gem, or dependency)
              begin
                gem_root = Gem::Specification.find_by_name("elx_app").gem_dir
              rescue Gem::MissingSpecError
                gem_root = File.expand_path('../../..', __dir__)
              end

              is_local_dev = File.exist?(File.join(gem_root, "elx_app.gemspec"))

              # Adjust app_dir based on context
              if is_local_dev
                # In local dev, create the app in apps/
                app_dir = File.join(gem_root, "apps", app_name.downcase)
              else
                # Otherwise, create the app in the current directory
                app_dir = app_name.downcase
              end

              app_module = app_name.split(/[-_]/).map(&:capitalize).join

              # Define template variables
              template_vars = {
                app_name: app_name,
                app_module: app_module,
                elx_app_version: ElxApp::VERSION,
                is_local_dev: is_local_dev
              }

              # Path to the template directory
              # template_root = File.expand_path("../../../app_templates/base_app", __dir__)
              template_root = File.join(gem_root, "app_templates/base_app")

              # Copy and render templates
              generate_from_templates(template_root, app_dir, template_vars)

              # Make the executable file executable
              File.chmod(0o755, "#{app_dir}/exe/#{app_name}")

              say "Initialized new CLI app in #{app_dir}/", :green
            end
          end

          private

          def generate_from_templates(template_root, app_dir, template_vars)
            # Walk through the template directory
            Dir.glob("#{template_root}/**/*", File::FNM_DOTMATCH).each do |template_path|
              next if File.directory?(template_path) || template_path.end_with?(".mustache") == false

              # Calculate the destination path
              relative_path = template_path.sub(/^#{Regexp.escape(template_root)}\//, "").sub(/\.mustache$/, "")
              dest_path = File.join(app_dir, relative_path.gsub("app", template_vars[:app_name]))

              # Ensure the destination directory exists
              FileUtils.mkdir_p(File.dirname(dest_path))

              # Read and render the template
              template_content = File.read(template_path)
              rendered_content = Mustache.render(template_content, template_vars)

              # Write the rendered content to the destination
              File.write(dest_path, rendered_content)
            end
          end
        end
      end
    end
  end
end
