# frozen_string_literal: true

require "rainbow"

def display_options(options)
  all = %w[app version usage banner output_level log log_file log_level default_log]
  puts Rainbow("---- options ------------------------------------------").yellow
  all.each do |opt|
    value = Rainbow(options.send(opt)).green
    printf "%<opt>15s: %<val>s\n", opt: opt, val: value
  end
  puts Rainbow("-------------------------------------------------------").yellow
end
