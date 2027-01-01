#!/usr/bin/env ruby
# frozen_string_literal: true

# Copyright (c) 2027, didier Belot :)

# Minimal example demonstrating the log generic options from ElxApp::Options

require "elx_app"
require "optparse"
require "logger"

class LogOptions < ElxApp::Options
  def selected_generics
    [:log]
  end
end

def main
  options = LogOptions.new
  parser = OptionParser.new
  options.define_options(parser)
  parser.parse!(ARGV)

  logfile = options.log_file || options.default_log if options.log
  logger = if options.log
             Logger.new(logfile).tap do |l|
               l.level = options.log_level.is_a?(Integer) ? options.log_level : Logger.const_get(options.log_level)
             end
           else
             Logger.new($stdout)
           end

  logger.info("Running #{options.app}... token: #{format("%08x", rand(16**8))}")
  display(logger, logfile) if logfile
rescue ElxApp::ExitError => e
  warn(e.formatted_message) if e.formatted_message
  exit(e.status_code)
rescue OptionParser::ParseError => e
  warn e.message
  exit 1
end

def display(logger, logfile)
  logger.close
  puts "Logfile: #{Rainbow(logfile).green}"
  File.read(logfile).split("\n").each { |line| puts line }
end

main if File.basename($PROGRAM_NAME) == File.basename(__FILE__)
