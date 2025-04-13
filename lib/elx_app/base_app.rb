# lib/elx_app/base_app.rb
# frozen_string_literal: true

require "thor"

# Internal files
require "elx_app/log"
require "elx_app/listener"
require "elx_app/pathutils"
require "elx_app/config"
require "elx_app/commands/init"
require "elx_app/commands/add_task"
require "elx_app/commands/config"

module ElxApp
  # Base class for CLI applications
  class BaseApp < Thor
    # Include utility modules
    include LogBlock
    include PathUtils
    include Commands::Init
    include Commands::AddTask
    extend Listener

    # Global options available to all commands
    class_option :verbose, type: :boolean, default: false, desc: "Run in verbose mode"

    # Ensure Thor exits with a non-zero status on failure (required for Thor 1.3.2+)
    def self.exit_on_failure?
      true
    end

    # Display the app's version (e.g., NewApp::VERSION)
    desc "version", "Display the app version"
    def version
      say "#{self.class.name.split("::").first} version #{self.class.const_get(:VERSION)}", nil, @stdout
    end

    # Custom method to invoke the config subcommand with the parent instance
    desc "config SUBCOMMAND [KEY] [VALUE]", "Manage configuration settings"
    def config(*args)
      # Create an instance of ConfigCommand, passing self (the BaseApp instance)
      config_command = ElxApp::Commands::ConfigCommand.new(self)
      # If no subcommand is provided, show help
      if args.empty?
        config_command.invoke(:help)
      else
        # Look up the subcommand and invoke it
        subcommand_name = args.first
        subcommand = config_command.class.commands[subcommand_name]
        if subcommand
          config_command.invoke_command(subcommand, args[1..-1])
        else
          say "ERROR: Unknown subcommand '#{subcommand_name}'", :red
          config_command.invoke(:help)
        end
      end
    end

    # Non-command methods (not exposed as CLI commands)
    no_commands do
      # Initialize the configuration object, loading from config.yaml if it exists
      def initialize_config
        @config ||= begin
          configure_config_path
          config_file = File.join(@config_path, "config.yaml")
          settings = { "path" => @config_path }
          if File.exist?(config_file)
            settings.merge!(YAML.load_file(config_file) || {})
          end
          ElxApp::Config.new(settings, app: find_app_name)
        end
      end
    end
  end
end
