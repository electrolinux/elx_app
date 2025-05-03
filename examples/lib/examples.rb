# frozen_string_literal: true

require "dotenv"
require "rainbow"

require "elx_app"

Dotenv.load("examples/lib/.env")
#
# Shared module for examples
#
module Examples
  #
  # Options class for examples
  #
  class Options < ElxApp::Options
    attr_reader :show_options, :template

    def define_app_options(parser)
      parser.on("-s", "--show-options", "Display configured options") { @show_options = true }
    end
  end

  def self.options_names
    %w[app version usage banner output_level log log_file log_level default_log]
  end

  # Initialize Display with INFO verbosity level
  def self.display
    ElxApp::Display.new(level: :info)
  end

  def self.show_options(options)
    all = self.options_names
    display = self.display
    display.title1("Options configuration", color: :yellow)
    all.each do |opt|
      value = options.send(opt)
      value = multilines(value) if value.is_a?(String) && value.include?("\n")
      value = value.nil? ? Rainbow("nil").red : Rainbow(value).green
      printf "%<opt>15s: %<val>s\n", opt: opt.gsub("_", "-"), val: value
    end
    puts Rainbow("-------------------------------------------------------").yellow
  end

  def self.multilines(value)
    lines = value.split("\n")
    first = lines.shift
    lines.map { |line| format "%<pad>16s %<line>s", pad: "", line: line }
         .unshift(first)
         .map { |line| Rainbow(line).green }
         .join("\n")
  end
end
