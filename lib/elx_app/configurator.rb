# frozen_string_literal: true

require "tty-prompt"

module ElxApp
  #
  # Helper class to prompt for missing configuration entries
  #
  class Configurator
    attr_reader :config, :prompt

    def initialize(config = {})
      @config = config
      @prompt = TTY::Prompt.new
    end

    # A hash of vars and methods to fill them (must be implemented by subclasses)
    # @return [Hash]
    # @raise [NotImplementedError] If not overridden
    # @example
    # {
    #   "name"   => :ask_name,
    #   "email"  => :ask_email
    # }
    def vars_and_methods
      raise NotImplementedError, "Subclasses must implement `vars_and_methods`"
    end

    # Ask/Confirm each vars
    def configure
      vars_and_methods.each do |entry, method|
        value = config.fetch(entry, nil)
        config_merge!(entry, send(method, default: value))
      end
    end

    # Ask only for missing vars
    def configure_missing
      vars_and_methods.each do |entry, method|
        value = config.fetch(entry, nil)
        next unless value.nil? || value.empty?

        config_merge!(entry, send(method))
      end
    end

    def config_merge!(entry, value)
      config.merge!({ entry => value })
    end
  end
end
