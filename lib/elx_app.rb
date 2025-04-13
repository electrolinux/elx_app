# frozen_string_literal: true

require_relative "elx_app/version"

module ElxApp
  class Error < StandardError; end

  # Path errors
  class PathError < Error
    attr_reader :path
    def initialize(path, msg = nil)
      @path = path
      super(msg || default_message)
    end

    def default_message
      "Problem along the path '#{path}'"
    end
  end

  class PathDoesNotExistError < PathError
    def default_message
      "Path '#{path}' does not exist"
    end
  end

  class PathNotReadableError < PathError
    def default_message
      "Path '#{path}' is not readable"
    end
  end

  class PathNotWritableError < PathError
    def default_message
      "Path '#{path}' is not writable"
    end
  end

  class CantCreatePathError < PathError
    def default_message
      "Can't create path '#{path}'"
    end
  end

  class FileNotFoundError < PathError
    def default_message
      "Can't find required file in '#{path}'"
    end
  end
end
