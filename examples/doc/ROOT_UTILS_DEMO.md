# RootUtils

`RootUtils` starts an application as root, relaunching it through sudo when needed.
It reuses the current Ruby interpreter, gem paths and active Bundler environment.
It works with mise, rbenv and system Ruby without loading root's shell configuration.
Root does not need a separate Ruby installation for this local development workflow.

## Application entry point

```ruby
require "elx_app"

class MyApp < ElxApp::Application
  include ElxApp::RootUtils

  def run
    puts "Running as UID #{Process.uid}"
  end
end

def main
  MyApp.ensure_root_app(argv: ARGV)
rescue ElxApp::ExitError => e
  warn(e.formatted_message) if e.formatted_message
  exit(e.status_code)
rescue ElxApp::Error => e
  warn(e.message)
  exit 1
end

main if File.basename($PROGRAM_NAME) == File.basename(__FILE__)
```

Help and version are parsed before escalation. They raise `ExitError` with status 0,
which the executable must translate to a process exit. A flag after `--` is an
argument; a help flag consumed as an option value does not bypass sudo.

## Local development with Bundler

For the environment problem and a detailed runner walkthrough, see the
[sudo development guide](SUDO_RUN.md).

From the project directory, as your regular user:

```bash
bundle config set --local path vendor/bundle
bundle install
bundle exec ruby -Ilib exe/my_application
```

The path is stored in `.bundle/config`, so exporting `BUNDLE_PATH` is unnecessary.
Exclude `.bundle/` and `vendor/bundle/` from version control. Install dependencies
as your regular user; sudo is only used to run the application.

For an executable without automatic escalation, use the development runner from
this repository, while staying in the target project's directory:

```bash
/path/to/elx_app/bin/sudo_run.sh exe/my_application "argument with spaces"
```

The runner and `RootUtils` share the same sudo command builder. Arguments and stdin
are preserved, and `-Ilib` makes the target project's library available.

The relaunched bundle uses the resolved bundle path and `BUNDLE_FROZEN=true` to
prevent lockfile changes. Ruby load paths and gem paths are passed explicitly.
Neither helper installs gems or Ruby for root. Other environment variables remain
subject to sudo's normal environment policy.

This workflow executes your user-owned code and dependencies with root privileges;
use it for trusted local projects. Application writes still happen as root, so
direct generated files and logs to suitable destinations. For permanent deployment,
use a Ruby installation and dependencies administered by root.
