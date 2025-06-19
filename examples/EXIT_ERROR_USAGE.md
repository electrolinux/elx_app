# ElxApp::ExitError Usage Guide

This guide explains how to use the improved `ElxApp::ExitError` class effectively in your applications.

## What Was Fixed

The original `ExitError` class had several critical issues:

1. **Immediate Exit**: Called `exit` in the constructor, preventing proper exception handling
2. **Broken Message Display**: The Rainbow formatting was applied but never displayed
3. **Poor Testability**: Couldn't be tested properly due to immediate exit
4. **Non-Standard Exception Pattern**: Didn't follow Ruby exception conventions

## The New Implementation

The fixed `ExitError` class now:

- ✅ Follows standard Ruby exception patterns
- ✅ Allows proper exception handling and testing
- ✅ Provides formatted message display when needed
- ✅ Maintains exit status code information
- ✅ Works seamlessly with the existing `app_quit` method

## Basic Usage

### Creating ExitError Instances

```ruby
# Default exit code (1) with no message
error = ElxApp::ExitError.new
puts error.status_code  # => 1
puts error.message      # => nil

# Custom exit code
error = ElxApp::ExitError.new(42)
puts error.status_code  # => 42

# Exit code with message
error = ElxApp::ExitError.new(2, "Configuration file not found")
puts error.status_code     # => 2
puts error.message         # => "Configuration file not found"
puts error.formatted_message  # => Colored red version of the message
```

### Exception Handling

```ruby
begin
  # Some operation that might fail
  raise ElxApp::ExitError.new(1, "Operation failed")
rescue ElxApp::ExitError => e
  puts "Exit code: #{e.status_code}"
  puts "Message: #{e.message}"
  # Handle the error appropriately
  exit(e.status_code) if needed
end
```

## Using with app_quit

The `ElxApp.app_quit` method now properly handles the new `ExitError`:

```ruby
# This will display the formatted message and exit with code 1
ElxApp.app_quit(status_code: 1, message: "Something went wrong")

# Success exit
ElxApp.app_quit(status_code: 0, message: "Operation completed")

# In test environment, it won't actually exit
ENV["APP_ENV"] = "test"
ElxApp.app_quit(status_code: 1, message: "Test message")  # Won't exit
```

## Common Patterns

### 1. CLI Command Processing

```ruby
def process_command(command)
  case command
  when "help"
    display_help
    raise ElxApp::ExitError.new(0, "Help displayed")
  when "version"
    display_version
    raise ElxApp::ExitError.new(0)
  else
    raise ElxApp::ExitError.new(1, "Unknown command: #{command}")
  end
rescue ElxApp::ExitError => e
  warn(e.formatted_message) if e.formatted_message
  exit(e.status_code)
end
```

### 2. File Processing with Different Error Codes

```ruby
def process_file(filename)
  unless File.exist?(filename)
    raise ElxApp::ExitError.new(2, "File not found: #{filename}")
  end
  
  unless File.readable?(filename)
    raise ElxApp::ExitError.new(3, "Permission denied: #{filename}")
  end
  
  # Process file...
  
rescue ElxApp::ExitError => e
  $stderr.puts e.formatted_message if e.formatted_message
  exit(e.status_code)
end
```

### 3. Validation with Early Exit

```ruby
def validate_config(config)
  errors = []
  
  errors << "Missing required field: name" unless config[:name]
  errors << "Invalid port number" unless config[:port].is_a?(Integer)
  
  unless errors.empty?
    message = "Configuration errors:\n" + errors.map { |e| "  - #{e}" }.join("\n")
    raise ElxApp::ExitError.new(1, message)
  end
end
```

## Testing ExitError

The new implementation is much easier to test:

```ruby
RSpec.describe "MyApp" do
  it "raises ExitError with correct status code" do
    expect { my_failing_operation }
      .to raise_error(ElxApp::ExitError) do |error|
        expect(error.status_code).to eq(2)
        expect(error.message).to include("expected error")
      end
  end
  
  it "formats error messages correctly" do
    error = ElxApp::ExitError.new(1, "Test message")
    expect(error.formatted_message).to be_a(String)
    # The formatted message will be colored red
  end
end
```

## Exit Code Conventions

Consider using these standard exit codes:

- `0`: Success
- `1`: General error
- `2`: Misuse of shell command (invalid arguments, missing files)
- `3`: Permission denied
- `4`: File/data corruption
- `64-78`: BSD exit codes for specific error types

## Migration from Old Code

If you were using the old `ExitError` directly:

```ruby
# Old (problematic) way:
raise ElxApp::ExitError.new(1, "Error message")  # Would exit immediately

# New way:
begin
  raise ElxApp::ExitError.new(1, "Error message")
rescue ElxApp::ExitError => e
  warn(e.formatted_message) if e.formatted_message
  exit(e.status_code)
end

# Or simply use app_quit:
ElxApp.app_quit(status_code: 1, message: "Error message")
```

## Best Practices

1. **Use app_quit for simple cases**: It handles formatting and exit properly
2. **Use ExitError directly for complex error handling**: When you need to catch and process the error
3. **Always provide meaningful messages**: Help users understand what went wrong
4. **Use appropriate exit codes**: Follow conventions for better shell integration
5. **Test in test environment**: Set `APP_ENV=test` to prevent actual exits during testing

## Example Application

See `examples/exit_error_example.rb` for a complete working example demonstrating all these patterns.