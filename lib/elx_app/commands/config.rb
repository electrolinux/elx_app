# lib/elx_app/commands/config.rb
# frozen_string_literal: true

module ElxApp
  module Commands
    class ConfigCommand < Thor
      # Initialize with the parent BaseApp instance
      def initialize(parent, *args)
        @parent = parent
        super(*args)
      end

      # Get the value of a configuration key
      desc "get KEY", "Get the value of a configuration key"
      def get(key)
        value = config.get(key)
        if value.nil?
          say "Key '#{key}' not found", :yellow
        else
          say "#{key}=#{value}", :green
        end
      end

      # Set the value of a configuration key and persist to file
      desc "set KEY VALUE", "Set the value of a configuration key"
      def set(key, value)
        config.set(key, value)
        config.write if config.writable_configfile?
        say "Set #{key}=#{value}", :green
      end

      # List all configuration settings, including nested ones
      desc "list", "List all configuration settings"
      def list
        settings = config.to_h
        if settings.empty?
          say "No configuration settings found", :yellow
        else
          print_nested_settings(settings)
        end
      end

      # Initialize a default configuration file if it doesn't exist
      desc "init", "Initialize a default configuration file"
      def init
        config_file = File.join(config.settings["path"], "config.yaml")
        unless File.exist?(config_file)
          default_settings = { "log_level" => "info" }
          File.write(config_file, default_settings.to_yaml)
          say "Initialized default config file at #{config_file}", :green
        else
          say "Config file already exists at #{config_file}", :yellow
        end
      end

      private

      # Access the config object from the parent BaseApp instance
      def config
        @parent.initialize_config
      end

      # Recursively print nested settings (e.g., log.level=debug)
      def print_nested_settings(settings, prefix = "")
        settings.each do |key, value|
          full_key = prefix.empty? ? key : "#{prefix}.#{key}"
          if value.is_a?(Hash)
            print_nested_settings(value, full_key)
          else
            say "#{full_key}=#{value}"
          end
        end
      end
    end
  end
end
