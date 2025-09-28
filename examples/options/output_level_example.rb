#!/usr/bin/env ruby
# frozen_string_literal: true

# Minimal example demonstrating the output_level generic options from ElxApp::Options

require "elx_app"
require "optparse"

class OutputLevelOptions < ElxApp::Options
  def selected_generics
    [:output_level]
  end
end

def main
  options = OutputLevelOptions.new
  parser = OptionParser.new
  options.define_options(parser)
  parser.parse!(ARGV)

  case options.output_level
  when "quiet"
    # In quiet mode, suppress output
  when "verbose"
    puts "Verbose mode: lots of output"
  else
    puts "Normal mode"
  end
end

main if $PROGRAM_NAME == __FILE__
