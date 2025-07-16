# RootUtils Demo

This demo shows how to use the `ElxApp::RootUtils` module to create applications that automatically escalate privileges when needed.

## What it demonstrates

- **Automatic privilege detection**: The app checks if it's running as root
- **Smart sudo escalation**: If not root, it automatically restarts with appropriate sudo command
- **rbenv compatibility**: Works correctly with rbenv environments and bundle exec
- **Shell detection**: Automatically detects and uses the correct shell for root

## Usage

### Run the demo:
```bash
./examples/root-utils-demo
```

### What happens:

1. **If you're already root**: The app runs normally and shows root operations
2. **If you're not root**: The app will:
   - Display "Reloading application with sudo..."
   - Automatically restart with the appropriate sudo command
   - Handle rbenv environments correctly if detected

### Expected output (when not root):
```
=== RootUtils Demo ===
This demo shows how to use the RootUtils module.
The application will automatically restart with sudo if not running as root.

Example 1: Creating app with auto_start (default behavior)
Reloading application with sudo...
[Password prompt for sudo]
MyRootApp initialized successfully!
Running as UID: 0
Running as user: root

=== MyRootApp Started ===
Performing root-only operations...
✓ Checking system configuration
✓ Accessing privileged resources
✓ Managing system services

=== Application completed successfully! ===
```

## How to use RootUtils in your own applications

```ruby
require 'elx_app/root_utils'

class MyApp
  include ElxApp::RootUtils
  
  def initialize(options: nil, logger: nil, config: nil, auto_start: true)
    # Your app initialization code
    start if auto_start
  end
  
  def start
    # Your app logic that requires root privileges
  end
end

# This will automatically handle privilege escalation
MyApp.ensure_root_app
```

## Features

- **rbenv Detection**: Automatically detects rbenv usage via environment variables or command availability
- **Shell Detection**: Identifies root's shell from `/etc/passwd` with fallback to bash
- **Bundle Exec Support**: Properly handles applications run via `bundle exec`
- **Backward Compatibility**: Falls back to simple sudo for non-rbenv environments

## Advanced sudo command (rbenv environments)

When rbenv is detected, the module generates commands like:
```bash
sudo -i -u root zsh -c 'source ~/.zshrc && cd /path/to/app && bundle exec ./app'
```

This ensures that:
- Root's shell environment is properly loaded
- The correct Ruby version is available
- Bundle dependencies are accessible
- The application runs in the correct directory context