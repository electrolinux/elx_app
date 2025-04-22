# frozen_string_literal: true

require_relative "elx_app/application"
require_relative "elx_app/config"
require_relative "elx_app/log"
require_relative "elx_app/options"
require_relative "elx_app/path_utils"
require_relative "elx_app/root_utils"
require_relative "elx_app/version"

# rubocop:disable Style/Documentation
module ElxApp
  # Default ElxAp::Error
  class Error < StandardError; end

  # Path-related errors
  class PathError < Error
    attr_reader :path

    def initialize(path, msg = nil)
      @path = path
      super(msg || default_message)
    end

    def default_message
      "Problem with path '#{path}'"
    end
  end

  class FileNotFoundError < PathError
    def default_message
      "No files found for '#{path}'"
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
end
# rubocop:enable Style/Documentation
