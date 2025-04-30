# frozen_string_literal: true

require "rainbow"

# Shared module for examples
#
module Examples
  # Options class for examples
  #
  class Options < ElxApp::Options
    attr_reader :show_options, :template

    def define_app_options(parser)
      parser.on("-s", "--show-options", "Display configured options") { @show_options = true }
      parser.on("-t", "--template FILE", "Use template file for output") { |file| @template = file }
    end
  end

  def self.show_options(options)
    all = %w[app version usage banner output_level log log_file log_level default_log template]
    puts Rainbow("---- options ------------------------------------------").yellow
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
