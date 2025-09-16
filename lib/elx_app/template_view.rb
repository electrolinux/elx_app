# frozen_string_literal: true

require "mustache"

require "elx_app"

module ElxApp
  ##
  # Custom Mustache view class for handling partials in templates
  #
  class TemplateView < Mustache
    attr_accessor :partials_path

    def initialize(partials_path = nil)
      super
      @partials_path = partials_path
    end

    def partial(name)
      return super(name) if @partials_path.nil?

      partial_file = File.join(@partials_path, "#{name}.mustache")
      return super(name) unless File.exist?(partial_file) && File.readable?(partial_file)

      File.read(partial_file)
    end

    # def []=(key, value)
    #   define_singleton_method(key.to_sym) { value }
    # end

    def method_missing(method, *args, &block)
      if @config && @config.respond_to?(method)
        @config.send(method, *args, &block)
      else
        super
      end
    end

    def respond_to_missing?(method, include_private = false)
      (@config && @config.respond_to?(method, include_private)) || super
    end
  end
end
