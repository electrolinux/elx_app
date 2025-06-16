# frozen_string_literal: true

require "rainbow"

module ElxApp
  ##
  # Our RootUtils module
  #
  module RootUtils
    ##
    # Helper to enforce app to be run as root
    #
    module ClassMethods
      # Creates an application instance with error handling
      # @param app [Class] Application class
      # @param options [ElxApp::Options, nil] Options instance
      # @param logger [Logger, nil] Logger instance
      # @param config [ElxApp::Config, nil] Config instance
      # @param auto_start [Boolean] Whether to automatically call start (default: true)
      # @return [Application]
      def ensure_root_app(options: nil, logger: nil, config: nil, auto_start: true)
        return new(options: options, logger: logger, config: config, auto_start: auto_start) if Process.uid.zero?

        puts Rainbow("Reloading application with sudo...").orangered
        via_bundle = $PROGRAM_NAME.match?(%r{^(exe|bin)/})
        be = via_bundle ? "bundle exec" : ""
        cmdline = "sudo #{be} #{$PROGRAM_NAME} #{ARGV.join(" ")}"
        exec(cmdline)
      end
    end

    def self.included(base)
      base.extend(ClassMethods)
    end
  end
end
