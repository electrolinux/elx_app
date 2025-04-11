# frozen_string_literal: true

require "thor"
require "logger"
require "elx_app/version"
require "elx_app/log"
require "elx_app/listener"

module ElxApp
  class Cli < Thor
    include LogBlock
    extend Listener

    class_option :verbose, type: :boolean, default: false, desc: "Enable verbose logging"
    class_option :quiet, type: :boolean, default: false, desc: "Suppress non-error output"

    def initialize(*args, stdout: STDOUT, **kwargs)
      super(*args, **kwargs)
      @stdout = stdout
      @logger = Logger.new(@stdout)
      @logger.level = options[:verbose] ? Logger::DEBUG : Logger::INFO
      @logger.level = Logger::ERROR if options[:quiet]
    end

    desc "version", "Display the ElxApp version"
    def version
      say "ElxApp version #{ElxApp::VERSION}", nil, @stdout
    end

    desc "do TASK", "Perform a task with logging and event hooks"
    def do(task)
      with_logging("Performing task '#{task}'", "info", log_return: options[:verbose]) do
        trigger_event(:before_do, task)
        sleep 1 # Simulate some work
        result = "Completed #{task}"
        trigger_event(:after_do, result)
        result
      end
    end

    no_commands do
      @events = %w[before_do after_do]
      define_events

      def trigger_event(event_name, data)
        listener = instance_variable_get("@#{event_name}_listener")
        listener&.call(self, data)
      end
    end
  end
end
