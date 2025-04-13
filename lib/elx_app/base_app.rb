# frozen_string_literal: true

# External gems
require "logger"
require "open3"
require "thor"

# Internal files
require "elx_app/commands/add_task"
require "elx_app/commands/init"
require "elx_app/listener"
require "elx_app/log"
require "elx_app/version"

module ElxApp
  # Base class for CLI applications
  class BaseApp < Thor
    include LogBlock
    include Commands::Init
    # include Commands::AddTask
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
      say "ElxApp version #{VERSION}", nil, @stdout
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

    private

    def run_command(command, *args)
      cmd = [command, *args].join(" ")
      with_logging("Running command '#{cmd}'", "info", log_return: options[:verbose]) do
        stdout, stderr, status = Open3.capture3(cmd)
        unless status.success?
          @logger.error("Command failed: #{cmd}")
          @logger.error(stderr) unless stderr.empty?
          raise "Command '#{cmd}' failed with exit code #{status.exitstatus}"
        end
        @logger.debug("Command output: #{stdout}") if options[:verbose]
        stdout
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
