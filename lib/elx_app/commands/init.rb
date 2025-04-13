# frozen_string_literal: true

# External gems
require "fileutils"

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

              # Create directory structure
              FileUtils.mkdir_p(app_dir)
              FileUtils.mkdir_p("#{app_dir}/lib/#{app_name}")
              FileUtils.mkdir_p("#{app_dir}/exe")
              FileUtils.mkdir_p("#{app_dir}/spec/unit")

              # Create Gemfile
              File.write("#{app_dir}/Gemfile", <<~GEMFILE)
                source "https://rubygems.org"

                # Use the local elx_app gem during development
                gem "elx_app"#{", path: \"../..\"" if is_local_dev}
                
                group :development, :test do
                  gem "rspec", "~> 3.0"
                  gem "pry"
                  gem "rubocop"
                end
              GEMFILE

              # Create gemspec
              File.write("#{app_dir}/#{app_name}.gemspec", <<~GEMSPEC)
                Gem::Specification.new do |spec|
                  spec.name          = "#{app_name}"
                  spec.version       = "0.1.0"
                  spec.authors       = ["Your Name"]
                  spec.email         = ["your.email@example.com"]
                  spec.summary       = "A CLI application built with ElxApp"
                  spec.files         = Dir["lib/**/*", "exe/**/*", "README.md"]
                  spec.bindir        = "exe"
                  spec.executables   = ["#{app_name}"]
                  spec.require_paths = ["lib"]

                  spec.required_ruby_version = ">= 3.2.0"

                  spec.add_dependency "elx_app", "~> #{ElxApp::VERSION}"
                end
              GEMSPEC

              # Create lib/app.rb
              File.write("#{app_dir}/lib/#{app_name}.rb", <<~LIB)
                # frozen_string_literal: true

                require "#{app_name}/version"
                require "#{app_name}/cli"

                module #{app_module}
                  # Your code goes here...
                end
              LIB

              # Create lib/app/version.rb
              File.write("#{app_dir}/lib/#{app_name}/version.rb", <<~VERSION)
                # frozen_string_literal: true

                module #{app_module}
                  VERSION = "0.1.0"
                end
              VERSION

              # Create lib/app/cli.rb
              File.write("#{app_dir}/lib/#{app_name}/cli.rb", <<~CLI)
                # frozen_string_literal: true

                require "elx_app/base_app"

                require "#{app_name}/version"

                module #{app_module}
                  class Cli < ElxApp::BaseApp
                    desc "version", "Display the #{app_module} version"
                    def version
                      say "#{app_module} version \#{#{app_module}::VERSION}", nil, @stdout
                    end

                    desc "hello", "Say hello"
                    def hello
                      say "Hello from #{app_module} CLI!"
                    end
                  end
                end
              CLI

              # Create exe/app
              File.write("#{app_dir}/exe/#{app_name}", <<~EXE)
                #!/usr/bin/env ruby

                # Add the lib directory to the load path
                $LOAD_PATH.unshift(File.expand_path("../lib", __dir__))

                require "#{app_name}/cli"

                #{app_module}::Cli.start(ARGV)
              EXE
              File.chmod(0o755, "#{app_dir}/exe/#{app_name}")

              # Create Rakefile
              File.write("#{app_dir}/Rakefile", <<~RAKEFILE)
                require "bundler/gem_tasks"
                require "rspec/core/rake_task"

                RSpec::Core::RakeTask.new(:spec) do |task|
                  task.verbose = false
                end

                task default: :spec
              RAKEFILE

              # Create README.md
              File.write("#{app_dir}/README.md", <<~README)
                # #{app_module}

                A CLI application built with ElxApp.

                ## Installation

                Run the following command to install dependencies:
                bundle install

                ## Usage

                Run the following command to use the CLI:
                bundle exec exe/#{app_name} hello
              README

              say "Initialized new CLI app in #{app_dir}/", :green
            end
          end
        end
      end
    end
  end
end
