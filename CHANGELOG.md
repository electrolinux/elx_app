## [Unreleased]

## [0.7.3] - 2027-01-02

### Added

- Add `--type` and an interactive application type selector to `create_app` for single file applications, the existing exe plus lib layout, and Bundler-ready ElxApp gems.
- Add `--flat` to write a single file application directly in the target path without its application subfolder.
- Render `create_app` skeletons from packaged Mustache templates.
- Add `--copyright [NAME]` and `--no-copyright` to `create_app`, and include optional copyright headers in generated Ruby sources using an explicit name, the gem author or the user's `git config user.name` when available.
- Raise an explicit `ElxApp::ExitError` pointing to the file and line from the custom Options skeleton until an application option is defined.

### Changed

- Store applications generated inside the ElxApp repository under `created_apps` at the project root instead of `examples/created_apps`.

## [0.7.2] - 2027-01-02

### Changed

- Group Dependabot minor and patch updates for development dependencies, and all GitHub Actions updates, into combined pull requests.
- Upgrade RuboCop to 1.93 and RuboCop RSpec to 3.11, and resolve the offenses reported by their new cops.

## [0.7.1] - 2027-01-01

### Changed

- Regenerate the RuboCop todo against the current codebase, dropping exclusions that no longer apply.
- Tighten the logger runtime dependency to `"~> 1.6"` and keep a single homepage metadata entry through `spec.homepage`, silencing the `gem build` warnings ahead of the first public release.

### Added

- Add contribution and security documents, and a code of conduct.
- Add CI, gem version and license badges to the README.
- Enable Dependabot updates for dependencies and GitHub Actions.

## [0.7.0] - 2027-01-01

### Changed

- Open the project publicly: publish to GitHub and target the public RubyGems.
- Reword the gemspec for a public audience and declare its homepage, source, changelog and issue tracker URIs; drop the private Gemstash push host.
- Document configuration persistence in the README: raw settings in the configfile, writable loader flushes through `Config#write`, read-only plugins kept as references.
- Rewrite the sudo development guide in English, without environment-specific paths.

### Removed

- Drop the empty RBS signature introduced with the gem skeleton.
- Move internal development artifacts out of the public tree: the outdated analysis report, and the local update-redmine hook file now gitignored.

### Added

- Add a GitHub Actions CI workflow running the specs and RuboCop on Ruby 3.2, 3.3 and 3.4.

## [0.6.1] - 2027-01-01

### Changed

- Update copyright years to 2027 in source headers and in the license, and add the missing copyright headers in `lib`, `exe` and `examples`.
- Align example entry point guards with the RubyGems wrapper convention used by bundled executables, and wrap `json_plugin_demo` in a `main` method so requiring the file no longer runs the demo.
- Start `basic-options-example` explicitly, and rescue `ElxApp::ExitError` and `OptionParser::ParseError` with explicit exit codes in options examples.
- Restore the `examples/sample.json` fixture to its initial content.
- Restore the `examples/config/demo-loader.yml` fixture to its initial content, without the demo-mutated `other_key` entry.
- Make `examples/demo-config` select its `output_level` generic through a dedicated `Options` subclass, and show the settings inspect only in verbose mode.
- Resolve displayed top-level values through `Config#get` in `examples/demo-config`, so `readfile:` entries show their file content, and remind to rerun to restore the fixture after the demo adds its key.

### Fixed

- Restore loader persistence through `Config#write`: writable `file:` loaders mirror the in-memory settings into their own source files, while the main configfile keeps its raw plugin references.
- Persist deletions of loader sub-keys through `Config#delete` into the loader source and keep the loader association, instead of dropping the plugin registration.
- Refuse deleting keys through read-only plugins, mirroring the write semantics.

## [0.6.0] - 2026-10-09

### Added

- Expose `Application#output_level` using Display verbosity constants, initialized from Options and synchronized after parsing.

### Changed

- Generate output-level examples using `Display.new(level: output_level)` to filter normal and verbose messages.
- Disable generic option groups by default (breaking change). Applications must declare supported groups with `use_generics`; Options subclasses select them with `selected_generics`.
- Reject invalid or incompatible generic group declarations when constructing an application; expose selections through `Options#generic_groups`.
- Remove unused generic flags from bundled executables and generated skeletons; replace the minimal Options choice with a multiple selector for generic groups and generate matching declarations with working usage examples.
- Expand the README with the user-side Bundler preparation required for sudo development.

### Fixed

- Honor an explicit `create_app --path` even when running inside the ElxApp repository, and list it under application options in help.
- Preserve explicit exit statuses in `Application.ensure_app`, including successful help and version exits.

## [0.5.5] - 2026-10-08

- Fix executable entry point guards for RubyGems wrappers, including generated applications.

## [0.5.4] - 2026-09-30

### Changed

- Relaunch root applications using the current Ruby and resolved Bundler environment instead of root's shell or rbenv setup.
- Preserve explicit arguments and Ruby load paths across privilege escalation.
- Add a development sudo runner using the project's local Bundler configuration.
- Document the sudo development workflow and refresh locked dependencies.

### Fixed

- Display help and version without sudo, while leaving exit handling to the executable.
- Isolate file-selection specs from locally installed dependencies.

## [0.5.3] - 2026-09-29

### Changed

- Write structured Markdown exports directly to `--path`, or to the project's `md` directory by default.
- Exclude files ignored by Git from structured and single-file Markdown exports.
- Add a minimal `hello_app` executable example.

### Fixed

- Declare `logger` as a runtime dependency for compatibility with Ruby 3.4 and later.
- Update specs for Ruby 3.4 compatibility.

## [0.5.2] - 2026-08-22

### Changed

- Make `gem_to_markdown` generate a structured Markdown tree by default.
- Preserve source directory layouts for `lib`, `spec`, and `exe`.
- Generate one Markdown file per source file, with the original path as heading.
- Support multiple source selections in a single invocation.
- Include gem metadata files and copy existing Markdown files unchanged for the `gem` selection.
- Keep the historical aggregated output through `-s` / `--single-file`.
- Resolve `--gem-path` and `--path` relative to the invocation directory.
- Avoid duplicating the gem name when the output path already ends with it.

### Fixed

- Skip missing optional files in aggregated Markdown exports.
- Prevent example applications from running when loaded as libraries.
- Update example applications to use the explicit `start(ARGV)` lifecycle.
- Update the JSON plugin example for writable plugin capabilities and canonical configuration initialization.
- Prevent the JSON example from modifying the repository's sample file.
- Restore `json_plugin.rb` as a non-executable support file.

## [0.5.1] - 2026-08-21

- Update the private Gemstash publishing host to `gemstash.oclane.net`.
- Ignore the local Codex resume script.

## [0.5.0] - 2026-08-17

- Make `Application` construction side-effect free; applications now start explicitly.
- Raise `ExitError` from library code and leave process termination to executables.
- Preserve `false` and `nil` configuration values and normalize public keys.
- Separate configuration loading from `Config.create_for_file`.
- Preserve raw plugin references for persistence and add plugin capabilities.
- Secure command argument handling and `sudo` relaunching.
- Run executable specs from the default Rake task.
- Make packaged files and executables deterministic without requiring Git.

## [0.4.3] - 2025-10-22

Fix the `ElxApp::Application.validate`
lib/elx_app/plugins/vars_loader.rb:
- add some comments about regex used in `extract_vars_from_string`

## [0.4.2] - 2025-10-12

Improve the VarsLoaderPlugin class:
- allow recursive key as var, e.g. base_path.alpine

Improve the BuilderPlugin class:
- use Config.from_file in place of YAML.safe_load

## [0.4.1] - 2025-09-28

Improving the Options class:
- delete the BaseOption class
- specify group of options via `selected_generics` method

Other:
- improve specs
- improve doc
- add options usages examples in `examples/options`


## [0.4.0] - 2025-09-24

Introducing the plugin system for loaders:
- add ElxApp::Plugin
- add ElxApp::BuilderPlugin
- add ElxApp::FileLoaderPlugin
- add ElxApp::ReaderPlugin
- add ElxApp::VarsLoaderPlugin

- remove ElxApp::ConfigBuilder
- remove ElxApp::ConfigLoader

Other changes:
- add a Copyright line everywhere :)
- improve `examples/show-yaml
- add `CliHelper` in elx_app.rb autoloader
- add a new `examples/json_plugin_demo`

## [0.3.20] - 2025-09-22

Allow Application to call `validate` when using BaseOptions
Add new loader prefix in config_loaders (VARS_LOADER_PREFIX)
Add a new VarLoader in `ElxApp::Structs`
Add a new `examples/app-with-base-options`

## [0.3.19] - 2025-09-16

Add a ElxApp::Structs modules for some simple Struct
Add a new loader prefix in config_loaders (FILE_READER_PREFIX)
Add a new `examples/demo-config`

## [0.3.18] - 2025-09-15

Fix TemplateView

## [0.3.17] - 2025-06-14

Fix Generator again (third fix)

## [0.3.16] - 2025-06-14

Fix Generator (2 times)

## [0.3.15] - 2025-09-14

- move TemplateView to its own file
- add /hooks file to update redmine

## [0.3.14] - 2025-09-14

New feature to allow mustache Generator to use partials templates
- partial path can be automatically detected if named `partials`
- custom partials path can be ser using the `partials_path`
  parameter when creating a new Generator

## [0.3.13] - 2025-09-06

Integrate text_files.rb from devtools

## [0.3.12] - 2025-09-05

Don't install any executable

## [0.3.11] - 2025-08-05

- Application changes:
  - automatically subscribe itself if it
    has a `parsed` method
  - add a new :opt_parser attribute

- add a Copyright comment in each files
- add a new FileDataReader module

- add a new `exe/update_file_section` app
- add a new `example/self-data` app

## [0.3.10] - 2025-07-16

Added rbenv support to ensure_root_app method
Improved `bundle exec` usage detection

## [0.3.9] - 2025-07-14

Cleanup after fix in ConfigLoader :)
Cleanup Rakefile

## [0.3.8] - 2025-07-14

Fix some nasty ConfigLoader bugs

## [0.3.7] - 2025-07-14

Improve ConfigLoader.add_loader_from_builder

## [0.3.6] - 2025-07-12

Second attempt to push to gemstash

## [0.3.5] - 2025-07-12

Fix annoying error message in application help page

## [0.3.4] - 2025-07-03

- Improve Configurator to allow more than String value

## [0.3.3] - 2025-06-19

- Fix ExitError class to follow standard Ruby exception patterns
  and enable proper testing
- Enhance PathUtils with input validation, infinite recursion protection,
  and improved error handling
- Fix all PathUtils test failures (49 tests now pass)
- Add comprehensive documentation in examples/ folder 
  (EXIT_ERROR_USAGE.md, PATH_UTILS_IMPROVEMENTS.md)

## [0.3.2] - 2025-06-18

Add a simplified `BaseOptions` class
Add a simple `Configurator` class (WIP)
Change some `Prompt` class methods signature

## [0.3.1] - 2025-06-16

Add `auto_start: true` to `Application.ensure_app`
Add `auto_start: true` to `Application.ensure_root_app`

## [0.3.0] - 2025-06-13

Get rid of the buggy `deep_merge` gem
Improve `Config` class and spec:
- remove `defaults:` argument in `initialize`
- add a `default_settings` method

## [0.2.9] - 2025-06-13

Improve `Config` class and spec

## [0.2.8] - 2025-06-13

Add `spec/support/yaml_spec.yml` to git repo

## [0.2.7] - 2025-06-13

Add `YamlShow` class and related spec
Add `examples/show-yaml` 
Improve `exe/gem-to-markdown`
Improve Application.parse rescue

## [0.2.6] - 2025-06-11

Add `Cli` to autoload in lib/elx_app.rb

## [0.2.5] - 2025-06-10

- improve `Cli` class
- extract methods from `Cli` class into `CliHelper` module
- improve documentation and tests

## [0.2.4] - 2025-06-09

- minor improvements

## [0.2.3] - 2025-06-02

- improve code coverage up to 100%
- more tests, and some minors improvements

## [0.2.2] - 2025-05-30

- add "deep_merge" gem

- **Improve `Config`**:

- rename `KeyNavigation` to `ConfigKeyNavigation`
- move it from `lib/exl_app/config.rb` to `lib/elx_app/config_key_navigation.rb`
- rename 'default_settings:' to 'defaults:' in `Config.initialize`
- add `app:` and `defaults:` to `self.from_file`
- add `app:` and `defaults:` to `self.new_from_file`
- add `app:` and `defaults:` to `self.build_from_yaml`
- remove `self.enrich_data` method
- only ensure `@setting` contains a `configfile` entry (dont enforce `path`)

## [0.2.1] - 2025-05-29

- improving code coverage (to 98%)
- simplify `Application.parse`
- improve `config.rb`

## [0.2.0] - 2025-05-25

- initial commit, restart from latest works on v0.1
