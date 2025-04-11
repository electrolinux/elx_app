# frozen_string_literal: true

require_relative "elx_app/version"

module ElxApp
  class Error < StandardError; end
  
  class MethodError < StandardError; end

  class CliError < StandardError
    attr_reader :output
    def initialize(message = nil, output = nil)
      super(message)
      @output = output
    end
  end

end
