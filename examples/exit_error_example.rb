#!/usr/bin/env ruby
# frozen_string_literal: true

# Copyright (c) 2025, didier Belot :)

# Example demonstrating the usage of ElxApp::ExitError
# This file shows various ways to use the ExitError class

require_relative "../lib/elx_app"

# Example 1: Basic ExitError usage
def example_basic_exit_error
  puts "\n=== Example 1: Basic ExitError Usage ==="

  begin
    # Create an ExitError with default status code (1)
    error = ElxApp::ExitError.new
    puts "Created ExitError with status code: #{error.status_code}"
    puts "Message: #{error.message || "nil"}"

    # Create an ExitError with custom status code
    error_with_code = ElxApp::ExitError.new(42)
    puts "Created ExitError with status code: #{error_with_code.status_code}"

    # Create an ExitError with status code and message
    error_with_message = ElxApp::ExitError.new(1, "Something went wrong!")
    puts "Created ExitError with status code: #{error_with_message.status_code}"
    puts "Message: #{error_with_message.message}"
    puts "Formatted message: #{error_with_message.formatted_message}"
  rescue StandardError => e
    puts "Caught exception: #{e.class} - #{e.message}"
  end
end

# Example 2: Using ExitError in exception handling
def example_exception_handling
  puts "\n=== Example 2: Exception Handling ==="

  begin
    # Simulate some operation that might fail
    raise ElxApp::ExitError.new(2, "Configuration file not found")
  rescue ElxApp::ExitError => e
    puts "Caught ExitError:"
    puts "  Status code: #{e.status_code}"
    puts "  Message: #{e.message}"
    puts "  Formatted message: #{e.formatted_message}"
    puts "  In a real application, this would exit with code #{e.status_code}"
  end
end

# Example 3: Using app_quit method (safe in test environment)
def example_app_quit
  puts "\n=== Example 3: Using app_quit Method ==="

  # Set test environment to prevent actual exit
  original_env = ENV.fetch("APP_ENV", nil)
  ENV["APP_ENV"] = "test"

  begin
    puts "Calling app_quit with success status..."
    ElxApp.app_quit(status_code: 0, message: "Operation completed successfully")
    puts "app_quit returned (didn't exit because we're in test mode)"

    puts "\nCalling app_quit with error status..."
    ElxApp.app_quit(status_code: 1, message: "Operation failed")
    puts "app_quit returned (didn't exit because we're in test mode)"
  ensure
    # Restore original environment
    ENV["APP_ENV"] = original_env
  end
end

# Example 4: Custom error handling with ExitError
def example_custom_error_handling
  puts "\n=== Example 4: Custom Error Handling ==="

  def process_file(filename)
    return true if filename == "valid.txt"

    case filename
    when "missing.txt"
      raise ElxApp::ExitError.new(2, "File '#{filename}' not found")
    when "permission.txt"
      raise ElxApp::ExitError.new(3, "Permission denied for '#{filename}'")
    when "corrupt.txt"
      raise ElxApp::ExitError.new(4, "File '#{filename}' is corrupted")
    else
      raise ElxApp::ExitError.new(1, "Unknown error processing '#{filename}'")
    end
  end

  files = ["valid.txt", "missing.txt", "permission.txt", "corrupt.txt", "unknown.txt"]

  files.each do |file|
    result = process_file(file)
    puts "✓ Successfully processed #{file}" if result
  rescue ElxApp::ExitError => e
    puts "✗ Failed to process #{file}:"
    puts "  Exit code: #{e.status_code}"
    puts "  Error: #{e.message}"
  end
end

# Example 5: Integration with other ElxApp components
def example_integration
  puts "\n=== Example 5: Integration Example ==="

  # Simulate a CLI application that might need to exit
  def simulate_cli_operation(command)
    case command
    when "help"
      puts "Available commands: help, version, process, invalid"
      ElxApp::ExitError.new(0, "Help displayed")
    when "version"
      puts "MyApp version 1.0.0"
      ElxApp::ExitError.new(0, "Version displayed")
    when "process"
      puts "Processing..."
      # Simulate successful processing
      ElxApp::ExitError.new(0, "Processing completed")
    else
      ElxApp::ExitError.new(1, "Unknown command: #{command}")
    end
  end

  commands = %w[help version process invalid]

  commands.each do |cmd|
    puts "\nExecuting command: #{cmd}"
    exit_info = simulate_cli_operation(cmd)

    if exit_info.status_code.zero?
      puts "✓ Command succeeded"
    else
      puts "✗ Command failed: #{exit_info.message}"
    end

    puts "  Would exit with code: #{exit_info.status_code}"
  end
end

# Run all examples
if __FILE__ == $PROGRAM_NAME
  puts "ElxApp::ExitError Examples"
  puts "=" * 50

  example_basic_exit_error
  example_exception_handling
  example_app_quit
  example_custom_error_handling
  example_integration

  puts "\n#{"=" * 50}"
  puts "All examples completed!"
  puts "\nNote: In a real application (not in test mode),"
  puts "ElxApp.app_quit would actually exit the process."
end
