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
        
        # Detect if we're using rbenv
        using_rbenv = rbenv_detected?
        
        # Get current working directory for rbenv context
        current_dir = Dir.pwd
        
        # Detect bundle exec usage
        via_bundle = !ENV['BUNDLE_BIN_PATH'].nil?
        
        if using_rbenv && via_bundle
          # Enhanced sudo command for rbenv + bundle exec
          root_shell = detect_root_shell
          cmdline = build_rbenv_sudo_command(root_shell, current_dir)
        else
          # Fallback to original logic
          be = via_bundle ? "bundle exec" : ""
          cmdline = "sudo #{be} #{$PROGRAM_NAME} #{ARGV.join(" ")}"
        end
        
        puts Rainbow("* about to run '#{cmdline}'...").red if ENV.fetch("APP_DEBUG", false)
        exec(cmdline)
      end
      
      private
      
      # Detect if rbenv is being used
      def rbenv_detected?
        # Check if RBENV_VERSION is set or if rbenv command exists
        !ENV['RBENV_VERSION'].nil? || 
        !ENV['RBENV_ROOT'].nil? || 
        !`which rbenv 2>/dev/null`.strip.empty?
      end
      
      # Detect root's shell
      def detect_root_shell
        # Try to get root's shell from /etc/passwd
        root_entry = File.readlines('/etc/passwd').find { |line| line.start_with?('root:') }
        if root_entry
          shell = root_entry.split(':').last.strip
          File.basename(shell)
        else
          'bash' # fallback
        end
      rescue
        'bash' # fallback on any error
      end
      
      # Build enhanced sudo command for rbenv environments
      def build_rbenv_sudo_command(shell, current_dir)
        # Get shell config file
        config_file = case shell
                     when 'zsh'
                       '~/.zshrc'
                     when 'bash'
                       '~/.bashrc'
                     else
                       '~/.profile'
                     end
        
        # Build the command
        "sudo -i -u root #{shell} -c 'source #{config_file} && cd #{current_dir} && bundle exec #{$PROGRAM_NAME} #{ARGV.join(" ")}'"
      end
    end

    def self.included(base)
      base.extend(ClassMethods)
    end
  end
end
