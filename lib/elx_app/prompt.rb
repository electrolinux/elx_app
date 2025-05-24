# frozen_string_literal: true

require "tty-prompt"
require "elx_app"

module ElxApp
  # Provides interactive CLI prompts for user input
  class Prompt
    attr_reader :prompt, :logger

    def initialize(logger: nil)
      @prompt = TTY::Prompt.new
      @logger = logger
    end

    # Asks a yes/no question
    #
    # @param question [String] The question to ask
    # @param default [Boolean] Default answer (true/false)
    # @return [Boolean] User's answer
    def yes?(question, default: nil)
      logger&.debug("Prompting: #{question}")
      prompt.yes?(question, default: default)
    end

    # Asks the user to select an option from a list
    #
    # @param question [String] The question or prompt message
    # @param choices [Array<String>] List of options
    # @return [String] Selected option
    def select(question, choices)
      logger&.debug("Prompting: #{question} (choices: #{choices.join(", ")})")
      prompt.select(question, choices)
    end

    # Asks for text input with optional validation
    #
    # @param question [String] The question or prompt message
    # @param options [Hash] Additional options (e.g., required: true)
    # @return [String] User's input
    def ask(question, **options)
      logger&.debug("Prompting: #{question}")
      prompt.ask(question, **options)
    end
  end
end
