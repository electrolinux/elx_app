# frozen_string_literal: true

# Copyright (c) 2027, didier Belot :)

require "elx_app/display"

module ElxApp
  class Application
    # Internal conversion between Options strings and Display verbosity constants.
    module OutputLevel
      LEVELS = {
        "info" => Display::Verbosity::INFO,
        "verbose" => Display::Verbosity::VERBOSE,
        "quiet" => Display::Verbosity::QUIET
      }.freeze
      private_constant :LEVELS

      private

      def sync_output_level
        @output_level = LEVELS.fetch(options.output_level) do
          raise ArgumentError, "Invalid application output level: #{options.output_level.inspect}"
        end
      end
    end
    private_constant :OutputLevel
  end
end
