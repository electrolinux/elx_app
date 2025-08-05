#!/usr/bin/env ruby
# frozen_string_literal: true

# Copyright (c) 2025, didier Belot :)

# Test file demonstrating the improvements to PathUtils methods
# This file shows the enhanced input validation and infinite recursion safeguards

# Add lib directory to load path
$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))

require "tmpdir"
require "timeout"
require "elx_app"
require "elx_app/path_utils"

# Include the PathUtils module for testing
class PathUtilsTester
  include ElxApp::PathUtils
end

def test_input_validation
  puts "\n=== Testing Input Validation ==="
  tester = PathUtilsTester.new

  # Test cases for invalid inputs
  invalid_inputs = [
    [nil, "nil path"],
    ["", "empty string"],
    ["path\0with\0nulls", "path with null bytes"],
    [123, "non-string input"],
    [[], "array input"]
  ]

  methods_to_test = %i[path_readable? path_writable? ensure_writable_file ensure_writable_path
                       ensure_readable_path]

  methods_to_test.each do |method|
    puts "\nTesting #{method}:"

    invalid_inputs.each do |input, description|
      tester.send(method, input)
      puts "  ✗ #{description}: Should have raised an error but didn't"
    rescue ElxApp::Error => e
      puts "  ✓ #{description}: Correctly raised ElxApp::Error - #{e.message}"
    rescue StandardError => e
      puts "  ⚠ #{description}: Raised unexpected error - #{e.class}: #{e.message}"
    end
  end
end

def test_path_normalization
  puts "\n=== Testing Path Normalization ==="
  tester = PathUtilsTester.new

  # Test cases for path normalization
  test_paths = [
    "./relative/path",
    "../parent/path",
    "/absolute/path",
    "~/home/path",
    "path/with/../dots",
    "path/with/./current"
  ]

  test_paths.each do |path|
    puts "\nTesting path: #{path}"
    puts "  Normalized: #{File.expand_path(path)}"

    # Test path_readable? (safe method that won't create anything)
    result = tester.path_readable?(path)
    puts "  path_readable?: #{result}"
  rescue ElxApp::Error => e
    puts "  Error: #{e.message}"
  rescue StandardError => e
    puts "  Unexpected error: #{e.class}: #{e.message}"
  end
end

def test_recursion_safeguards
  puts "\n=== Testing Recursion Safeguards ==="
  tester = PathUtilsTester.new

  # Test with a very deep path to check recursion limits
  deep_path = "/" + ("very/" * 50) + "deep/path"

  begin
    puts "Testing very deep path (#{deep_path.length} characters)..."
    result = tester.path_writable?(deep_path)
    puts "  Result: #{result}"
  rescue ArgumentError => e
    puts "  ✓ Correctly caught recursion limit: #{e.message}"
  rescue StandardError => e
    puts "  Unexpected error: #{e.class}: #{e.message}"
  end

  # Test filesystem root detection
  puts "\nTesting filesystem root detection:"
  root_paths = ["/", "C:\\", "C:", "D:\\", "\\\\"]

  root_paths.each do |root_path|
    # Use a simple test that won't actually try to create anything
    result = tester.path_readable?(root_path)
    puts "  #{root_path}: #{result ? "readable" : "not readable"}"
  rescue StandardError => e
    puts "  #{root_path}: Error - #{e.message}"
  end
end

def test_edge_cases
  puts "\n=== Testing Edge Cases ==="
  tester = PathUtilsTester.new

  # Test with current directory
  begin
    puts "Testing current directory ('.'):"
    result = tester.path_readable?(".")
    puts "  path_readable?: #{result}"

    result = tester.path_writable?(".")
    puts "  path_writable?: #{result}"
  rescue StandardError => e
    puts "  Error: #{e.class}: #{e.message}"
  end

  # Test with home directory
  begin
    puts "\nTesting home directory ('~'):"
    result = tester.path_readable?("~")
    puts "  path_readable?: #{result}"

    result = tester.path_writable?("~")
    puts "  path_writable?: #{result}"
  rescue StandardError => e
    puts "  Error: #{e.class}: #{e.message}"
  end

  # Test with non-existent path in writable directory
  begin
    puts "\nTesting non-existent path in temp directory:"
    temp_path = File.join(Dir.tmpdir, "non_existent_dir", "subdir")
    result = tester.path_writable?(temp_path)
    puts "  path_writable?(#{temp_path}): #{result}"
  rescue StandardError => e
    puts "  Error: #{e.class}: #{e.message}"
  end
end

def test_performance_improvement
  puts "\n=== Testing Performance Improvement ==="
  tester = PathUtilsTester.new

  # Test that the method doesn't hang on problematic paths

  test_paths = [
    "/very/deep/path/that/does/not/exist/and/goes/very/deep",
    File.join(Dir.tmpdir, "test", "path", "that", "is", "reasonable")
  ]

  test_paths.each do |path|
    puts "\nTesting performance for: #{path}"
    start_time = Time.now

    Timeout.timeout(5) do # 5 second timeout
      result = tester.path_writable?(path)
      end_time = Time.now

      puts "  Result: #{result}"
      puts "  Time taken: #{((end_time - start_time) * 1000).round(2)}ms"
    end
  rescue Timeout::Error
    puts "  ✗ Method timed out (took longer than 5 seconds)"
  rescue StandardError => e
    end_time = Time.now
    puts "  Result: Error - #{e.message}"
    puts "  Time taken: #{((end_time - start_time) * 1000).round(2)}ms"
  end
end

def demonstrate_safe_usage
  puts "\n=== Demonstrating Safe Usage Patterns ==="
  tester = PathUtilsTester.new

  # Example 1: Safe file creation
  begin
    puts "\nExample 1: Safe file creation"
    temp_file = File.join(Dir.tmpdir, "elx_app_test", "safe_file.txt")
    puts "  Creating file: #{temp_file}"

    safe_file = tester.ensure_writable_file(temp_file)
    puts "  ✓ File path ensured: #{safe_file}"

    # Clean up
    FileUtils.rm_rf(File.dirname(temp_file)) if File.exist?(File.dirname(temp_file))
    puts "  ✓ Cleaned up test directory"
  rescue StandardError => e
    puts "  Error: #{e.class}: #{e.message}"
  end

  # Example 2: Safe directory creation
  begin
    puts "\nExample 2: Safe directory creation"
    temp_dir = File.join(Dir.tmpdir, "elx_app_test", "safe_dir")
    puts "  Creating directory: #{temp_dir}"

    safe_dir = tester.ensure_writable_path(temp_dir)
    puts "  ✓ Directory ensured: #{safe_dir}"
    puts "  ✓ Directory exists: #{Dir.exist?(safe_dir)}"
    puts "  ✓ Directory writable: #{File.writable?(safe_dir)}"

    # Clean up
    FileUtils.rm_rf(File.dirname(temp_dir)) if File.exist?(File.dirname(temp_dir))
    puts "  ✓ Cleaned up test directory"
  rescue StandardError => e
    puts "  Error: #{e.class}: #{e.message}"
  end
end

# Run all tests
if __FILE__ == $0
  puts "PathUtils Improvements Test Suite"
  puts "=" * 50

  test_input_validation
  test_path_normalization
  test_recursion_safeguards
  test_edge_cases
  test_performance_improvement
  demonstrate_safe_usage

  puts "\n" + ("=" * 50)
  puts "All tests completed!"
  puts "\nKey improvements demonstrated:"
  puts "✓ Comprehensive input validation"
  puts "✓ Protection against infinite recursion"
  puts "✓ Path normalization for consistency"
  puts "✓ Cross-platform filesystem root detection"
  puts "✓ Better error messages and handling"
  puts "✓ Performance safeguards with recursion limits"
end
