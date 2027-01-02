# ElxApp

[![CI](https://github.com/electrolinux/elx_app/actions/workflows/ci.yml/badge.svg)](https://github.com/electrolinux/elx_app/actions/workflows/ci.yml)
[![Gem Version](https://img.shields.io/gem/v/elx_app.svg)](https://rubygems.org/gems/elx_app)
[![License: MIT](https://img.shields.io/badge/License-MIT-informational.svg)](./LICENSE.txt)

ElxApp is a small Ruby framework for command-line applications. It provides a predictable application lifecycle, reusable options, YAML configuration with plugins, command execution, formatted output, prompts, and file-generation helpers.

ElxApp 0.7 requires Ruby 3.2 or newer.

## Installation

Add the gem from your configured source:

```ruby
gem "elx_app", "~> 0.7.0"
```

Then run `bundle install`.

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

main if File.basename($PROGRAM_NAME) == File.basename(__FILE__)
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

Generic options are disabled by default. Select the groups your application actually uses in its Options subclass, and declare the supported groups in `Application#use_generics`:

```ruby
class MyOptions < ElxApp::Options
  protected

  def selected_generics
    [:output_level]
  end
end

class MyApp < ElxApp::Application
  def use_generics
    [:output_level]
  end

  def run
    display = ElxApp::Display.new(level: output_level)
    display.info("Result")
    display.verbose("Additional details")
  end
end

MyApp.new(options: MyOptions.new).start(ARGV)
```

The available groups are `:output_level`, `:log`, and `:config`. `Options#generic_groups` exposes the selection. Construction raises `ArgumentError` for invalid declarations or selected groups absent from `use_generics`. An application may support more groups than its Options instance selects.

`--verbose` and `--quiet` both set the single `options.output_level` attribute to `"verbose"` or `"quiet"`; without either flag its value is `"info"` for normal output. The flags cannot be combined.

`Application#output_level` exposes the matching numeric constants from `Display::Verbosity`: `INFO` (2), `VERBOSE` (1), or `QUIET` (3). The value is initialized from Options at construction and refreshed after successful parsing, before the `parsed` event, validation, and `run`. Without the output group, the default is `INFO`. Unknown values are rejected.

Build a Display after parsing, for example in `run`, using `Display.new(level: output_level)` as above. Its `info` and `verbose` methods filter messages for the selected level; quiet suppresses both while still allowing higher-priority messages. Application does not automatically create or update Display instances.

For `:log` and `:config`, the base `validate` method prepares the logger and loads configuration. Applications overriding `validate` must call `super` when using this preparation, then actually use the logger or configuration in their behavior.

When migrating, explicitly select and declare the groups previously inherited by default, remove unused groups, and test their observable effects. A declaration checks compatibility; it does not prove an option has an effect.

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

## Configuration persistence

`Config#write` writes the raw settings to the file declared by `configfile`, while writable loaders follow the in-memory settings into their own source files.

- Keys loaded by a `file:` plugin are flushed back into their own source file, so in-memory modifications survive `write`. The main configfile keeps the `file:` reference instead of inlining the resolved content.
- Sub-key deletions reached through `Config#delete` propagate to the loader source and keep the loader association.
- Read-only plugins are never inlined: `readfile:` values are re-read from disk on every access, and readers, vars and builders keep their raw references in the persisted configuration.

## Included executables

- `create_app` generates an ElxApp-based application skeleton. An explicit `--path` always selects the destination. Without it, generation defaults to `created_apps` at the root of this repository; elsewhere, the destination is prompted with the current directory as default.

  The application type can be selected interactively or with `--type`: `single_file` (a standalone executable script), `exe_lib` (default: `exe/` plus `lib/<app>/`), or `gem` (a Bundler-ready gem skeleton with gemspec, `Gemfile`, `Rakefile`, README and license). For `single_file`, the script is placed in an application subfolder by default; pass `--flat` to write it directly in the target path. File skeletons are rendered from packaged Mustache templates.

  The Options class can be standard or custom. A multiple selector lets you choose `output_level`, `log`, and `config` (none selected by default). Standard uses an alias when no group is selected, or a subclass selecting the requested groups; custom also includes a `define_app_options` method that raises an `ElxApp::ExitError` pointing to the file and line until at least one application option is declared. The generated application declares matching `use_generics` and demonstrates the selected groups: quiet/verbose output, application logging, and a YAML `message` setting with a default greeting. Quiet suppresses console output while preserving requested logs.

  Use `-c`/`--copyright [NAME]` to add a copyright header to generated Ruby sources; without `NAME`, the header uses the resolved default name and asks for one if none is available. Use `--no-copyright` to omit the header for every application type. Without either option, the configurator decides: `gem` applications use the gem author, while `single_file` and `exe_lib` applications use `git config user.name` when available and omit the header otherwise.

  For the `gem` type, the gemspec uses your `git config user.name` and `user.email` as defaults and prompts for them when they are missing.

- `gem_to_markdown` exports gem sources to Markdown.
- `update_file_section` replaces a marked section in a text file.

## Development

Install dependencies and run all checks:

```sh
bin/setup
bundle exec rake
```

Run the complete RSpec suite directly with `bundle exec rspec`.

To test a local Ruby executable as root with your current mise/rbenv Ruby, first
prepare the project as your normal user. From its root directory, with your
development Ruby active:

```sh
bundle config set --local path vendor/bundle
bundle install
bundle check
```

Bundler saves `BUNDLE_PATH: "vendor/bundle"` in `.bundle/config`, so subsequent
commands do not need an exported `BUNDLE_PATH`. Add `.bundle/` and `vendor/bundle/`
to `.gitignore`; these are local files, not sources to publish.

Install dependencies as your normal user. Running `sudo bundle install` can
create root-owned files in the project and modify the lockfile if dependency
resolution is needed.

Then run the executable through the development sudo runner:

```sh
bin/sudo_run.sh examples/hello_app "Jean Dupont"
```

See the [sudo development guide](examples/doc/SUDO_RUN.md#prepare-the-project-as-a-regular-user) for the environment
problem, persistent Bundler configuration, usage from another project, and the
relationship with `RootUtils`.

Build and inspect the gem with:

```sh
gem build elx_app.gemspec
gem contents ./elx_app-*.gem
```

## License

ElxApp is available under the MIT License. See `LICENSE.txt`.
