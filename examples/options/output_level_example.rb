#!/usr/bin/env ruby
# frozen_string_literal: true

# Copyright (c) 2027, didier Belot :)

# Minimal example demonstrating the output_level generic options from ElxApp::Options

require "elx_app"
require "optparse"

class OutputLevelApp < ElxApp::Application
  class Options < ElxApp::Options
    def selected_generics
      [:output_level]
    end
  end

  def use_generics
    [:output_level]
  end

  def run
    display = ElxApp::Display.new(level: output_level)
    display.info("Normal mode")
    display.verbose("Verbose mode: lots of output")
  end
end

def main
  OutputLevelApp.new(options: OutputLevelApp::Options.new).start(ARGV)
rescue ElxApp::ExitError => e
  warn(e.formatted_message) if e.formatted_message
  exit(e.status_code)
end

main if File.basename($PROGRAM_NAME) == File.basename(__FILE__)
