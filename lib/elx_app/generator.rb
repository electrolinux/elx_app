# frozen_string_literal: true

require "mustache"
require "wisper"

require "elx_app/config"
require "elx_app/path_utils"

# Template generator for CLI applications
#
module ElxApp
  ##
  # Custom Mustache view class for handling partials
  #
  class TemplateView < Mustache
    attr_accessor :partials_path

    def initialize(partials_path = nil)
      super()
      @partials_path = partials_path
    end

    def partial(name)
      return super(name) if @partials_path.nil?

      partial_file = File.join(@partials_path, "#{name}.mustache")
      return super(name) unless File.exist?(partial_file) && File.readable?(partial_file)

      File.read(partial_file)
    end
  end

  ##
  # Generate content based on a mustache template and a config
  #
  class Generator
    include PathUtils
    include Wisper::Publisher

    attr_reader :template, :config, :partials_path

    # @param template_file [String] Path to the Mustache template file
    # @param config [ElxApp::Config] Configuration object with template data
    # @param partials_path [String, nil] Optional path to partials directory
    def initialize(template_file:, config:, partials_path: nil)
      raise ArgumentError, "Config must be an ElxApp::Config instance" unless config.is_a?(ElxApp::Config)
      raise ArgumentError, "Template file must be specified" if template_file.nil? || template_file.empty?

      @template = load_template(template_file)
      @config   = config
      @partials_path = determine_partials_path(template_file, partials_path)
    end

    # Renders the template with the configuration data
    # @return [String] Rendered template output
    def render
      event = { template: template, config: config, rendered: nil }
      broadcast(:before_render, event)
      
      if event.fetch(:rendered).nil?
        view = TemplateView.new(@partials_path)
        rendered = view.render(template, config.settings)
      else
        rendered = event.fetch(:rendered)
      end
      
      event = { rendered: rendered }
      broadcast(:after_render, event)
      event[:rendered]
    end

    private

    # Loads the template file
    # @param file [String] Path to the template file
    # @return [String] Template content
    def load_template(file)
      ensure_readable_path(File.dirname(file))
      raise FileNotFoundError, file unless File.exist?(file) && File.readable?(file)

      File.read(file)
    end

    # Determines the partials path based on configuration or default location
    # @param template_file [String] Path to the main template file
    # @param configured_path [String, nil] Explicitly configured partials path
    # @return [String, nil] Path to partials directory or nil if not found
    def determine_partials_path(template_file, configured_path)
      # Use explicitly configured path if provided
      if configured_path
        return File.expand_path(configured_path) if Dir.exist?(configured_path)
        return nil
      end

      # Default: look for 'partials' subfolder in template directory
      template_dir = File.dirname(template_file)
      default_partials_path = File.join(template_dir, "partials")
      
      Dir.exist?(default_partials_path) ? default_partials_path : nil
    end
  end
end
