# frozen_string_literal: true

# Copyright (c) 2025-2027, didier Belot :)

require "elx_app/text_files"

module ElxApp
  # Helper for testing ElxApp::TextFiles module
  class TfDemo
    include TextFiles

    attr_reader :logger
  end
end
