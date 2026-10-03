# ElxApp

ElxApp is a small Ruby framework for command-line applications. It provides a predictable application lifecycle, reusable options, YAML configuration with plugins, command execution, formatted output, prompts, and file-generation helpers.

ElxApp 0.5 requires Ruby 3.2 or newer.

## Installation

Add the gem from your configured source:

```ruby
gem "elx_app", "~> 0.5"
```

Then run `bundle install`.

For the private development repository, use its Git remote if you have access:

```ruby
gem "elx_app", git: "git@git-ha:elx_app.git", branch: "master"
```

## A minimal application

Subclass `ElxApp::Application` and implement `run`. Construction does not execute the application; call `start` explicitly at the executable boundary.

```ruby
#!/usr/bin/env ruby
# frozen_string_literal: true

require "elx_app"

class HelloApp < ElxApp::Application
  def run
    puts "Hello #{args.first || 'world'}"
  end
end

def main
  options = ElxApp::Options.new(
    app: File.basename($PROGRAM_NAME),
    version: "1.0.0",
    usage: "Say hello\nUsage: hello [options] [name]"
  )
  HelloApp.new(options: options).start(ARGV)
rescue ElxApp::ExitError => e
  warn(e.formatted_message) if e.formatted_message
  exit(e.status_code)
rescue ElxApp::Error => e
  warn(e.message)
  exit 1
end

main if $PROGRAM_NAME == __FILE__
```

`start` performs option parsing, broadcasts the `parsed` event, validates logging and configuration, then calls `run`.

## Custom options

Application-specific options can be declared with `OptionParser`:

```ruby
class HelloOptions < ElxApp::Options
  attr_reader :greeting

  def define_app_options(parser)
    parser.on("--greeting TEXT", "Greeting to display") do |text|
      @greeting = text
    end
  end
end
```

Generic output, logging, and configuration options are enabled by default. Override `selected_generics` to select a subset.

## Configuration

Load an existing YAML file explicitly:

```ruby
config = ElxApp::Config.from_file("config.yml")
config.get("server.port", 8080)
config.set("server.port", 9000)
config.write
```

`from_file` raises `ElxApp::ConfigFileNotFoundError` when the file is missing, and `ElxApp::ConfigParseError` when its content is not a valid YAML hash. To prepare a new configuration, use the separate creation API:

```ruby
config = ElxApp::Config.create_for_file("new-config.yml")
config.set("server.port", 9000)
config.write
```

Configuration plugins are selected by value prefixes:

```yaml
database: file:database.yml
secret: readfile:/run/secrets/password
message: "vars:Hello {user.name}"
inventory: builder:hosts/*.yml
```

- `file:` loads a YAML section from another file and supports writes.
- `readfile:` reads a text file and is read-only.
- `vars:` interpolates configuration keys and is read-only.
- `builder:` builds a mapping from matching YAML files and is read-only.

`config.to_h` returns resolved settings. `config.to_raw_h` returns the canonical representation used for persistence, including plugin references.

## Included executables

- `create_app` generates an ElxApp-based application skeleton.
- `gem_to_markdown` exports gem sources to Markdown.
- `update_file_section` replaces a marked section in a text file.

## Development

Install dependencies and run all checks:

```sh
bin/setup
bundle exec rake
```

Run the complete RSpec suite directly with `bundle exec rspec`.

To test a local Ruby executable as root with your current mise/rbenv Ruby:

```sh
bundle config set --local path vendor/bundle
bundle install
bin/sudo_run.sh examples/hello_app "Jean Dupont"
```

See the [sudo development guide](examples/doc/SUDO_RUN.md) for the environment
problem, persistent Bundler configuration, usage from another project, and the
relationship with `RootUtils`.

Build and inspect the gem with:

```sh
gem build elx_app.gemspec
gem contents ./elx_app-*.gem
```

## License

ElxApp is available under the MIT License. See `LICENSE.txt`.
