# frozen_string_literal: true

# Copyright (c) 2025-2027, didier Belot :)

require "rainbow"
require "rbconfig"
require "shellwords"

module ElxApp
  ##
  # Our RootUtils module
  #
  module RootUtils
    # Builds a sudo argument array using the caller's Ruby and active bundle.
    def self.sudo_command(argv:, program: $PROGRAM_NAME, load_paths: $LOAD_PATH)
      ruby = RbConfig.ruby
      environment = ruby_environment(ruby)
      command = [ruby]
      if ENV["BUNDLE_BIN_PATH"] && defined?(Bundler)
        environment.merge!(bundle_environment)
        command.push(Gem.bin_path("bundler", "bundle", Bundler::VERSION), "exec", ruby)
      end
      command.push("-I", load_paths.join(File::PATH_SEPARATOR)) unless load_paths.empty?
      command.push(File.expand_path(program), *argv)
      ["sudo", "-H", "--", "env", *environment.map { |key, value| "#{key}=#{value}" }, *command]
    end

    def self.ruby_environment(ruby)
      {
        "PATH" => [File.dirname(ruby), ENV.fetch("PATH", "")].join(File::PATH_SEPARATOR),
        "GEM_HOME" => Gem.dir,
        "GEM_PATH" => Gem.path.join(File::PATH_SEPARATOR)
      }
    end
    private_class_method :ruby_environment

    def self.bundle_environment
      {
        "BUNDLE_GEMFILE" => Bundler.default_gemfile.to_s,
        "BUNDLE_PATH" => Bundler.bundle_path.to_s,
        "BUNDLE_FROZEN" => "true"
      }.tap do |environment|
        %w[BUNDLE_WITH BUNDLE_WITHOUT BUNDLE_DISABLE_SHARED_GEMS].each do |key|
          value = Bundler.settings[key.delete_prefix("BUNDLE_").downcase]
          environment[key] = Array(value).join(":") unless value.nil?
        end
      end
    end
    private_class_method :bundle_environment

    ##
    # Helper to enforce app to be run as root
    #
    module ClassMethods
      # Creates an application instance with error handling
      # @param options [ElxApp::Options, nil] Options instance
      # @param logger [Logger, nil] Logger instance
      # @param config [ElxApp::Config, nil] Config instance
      # @param argv [Array<String>] Arguments preserved across sudo
      # @return [Application]
      # @raise [ExitError] Must be translated to exit by the executable
      def ensure_root_app(options: nil, logger: nil, config: nil, argv: ARGV)
        root = Process.uid.zero?
        instance = new(options: options, logger: logger, config: config) if root || informational_arguments?(argv)
        return instance.tap { |app| app.start(argv) } if root

        # Let OptionParser distinguish actual help flags from option values.
        instance&.parse(argv.dup)
        relaunch_as_root(argv)
      end

      private

      def relaunch_as_root(argv)
        puts Rainbow("Reloading application with sudo...").orangered

        command = RootUtils.sudo_command(argv: argv)

        puts Rainbow("* about to run '#{Shellwords.join(command)}'...").red if ENV.fetch("APP_DEBUG", false)
        exec(*command)
      end

      def informational_arguments?(argv)
        argv.take_while { |argument| argument != "--" }.intersect?(%w[-h --help -v --version])
      end
    end

    def self.included(base)
      base.extend(ClassMethods)
    end
  end
end
