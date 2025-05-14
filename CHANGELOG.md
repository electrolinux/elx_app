## [Unreleased]

## [0.1.20] - 2025-05-14

- add gems `yard` and `simplecov`
- based on rubocop offenses:
  - refactor `Application.initialize_config`
  - refactor `Cli.pipeline`
  - refactor `Config.from_file`
  - refactor `Display`
  - refactor `Display::TextFormatter`
  - refactor `FileSectionUpdater`

## [0.1.19] - 2025-05-13

- Improve `spec/integration_helper.rb` (and integration specs)
- Remove `app_templates` and `apps` folders

## [0.1.18] - 2025-05-11

- Improve `Generator`, add `before_render` and `after_event` events

## [0.1.17] - 2025-05-06

- Improve `ConfigBuilder` glob error report
- Improve (?) 'Config.form_file', don't use `tap`

## [0.1.16] - 2025-05-06

- Fix `ElxApp::ConfigLoader`
- Fix `ElxApp::ConfigBuilder`
- Improve `ElxApp::Config`
- Augment and improve tests

## [0.1.15] - 2025-05-05

- Add `ElxApp::ConfigBuilder` class + spec file
- Add `ElxApp::ConfigLoader` module (with code from `ElxApp::Config`)
- Fixed bug in `examples/file_section_updater/from_file`
- Improved `ElxApp::FileSectionUpdater`
- Ajusted specs
- Silented rubocop until next spring :)

## [0.1.14] - 2025-05-03

  - Improved `examples/lib/examples.rb`
  - Fixed `examples/lscat`
  - Augmented `ElxApp` with `CliError` class
  - Improved `ElxApp::Display`, with modules splitted in `lib/elx_app/display`:
    - `ElxApp::Display::MarkdownFormatter`
    - `ElxApp::Display::TextFormatter`
    - `ElxApp::Display::Verbosity`
  - Improved `ElxApp::FileSectionUpdater`
  - Improved and added specs
  - Improved and added examples

  - Added `ElxApp::Cli` class

## [0.1.13] - 2025-04-30

- Replaced `ElxApp::Listener` with `wisper` for events handling.
- Added `ElxApp::Generator` to support Mustache template rendering. (WIP)
- Added `ElxApp::FileSectionUpdater` to update file sections between markers. (WIP)
- Fixed RuboCop `RSpec/SpecFilePathFormat` by moving `spec/unit` to `spec/elx_app`
- Added missing `require "tmpdir"` in spec files.
- Improved unit tests

## [0.1.12] - 2025-04-28

- Added `--config` and `--config-file FILE` options to load configuration files via `ElxApp::Config`.
- improved unit tests
- fixed nasty bugs around `Config` and `PathUtils`
- removed `PathUtils.file_writable?`
- added `PathUtils.ensure_writable_file`

## [0.1.11] - 2025-04-26

- starting integration testing
- simplified `ExitError` class (always call exit)
- improved `Log` to prevent double log on error

## [0.1.10] - 2025-04-25

- Improved log related options in `ElxApp::Options`
- Improved `ElxApp::Application.parse` method
- Improved examples:
  - Avoid using `ElxApp.app_quit`  in `main` methods
  - Add a new `examples/lib/examples.rb` helper
- New `cidr` application example

## [0.1.9] - 2025-04-23

- Add a new `ElxApp::ExitError` class, along with a new `ElxApp::app_quit` method
- Fixed `ElxApp::Log` to properly handle invalid and `nil` loggers, raising `"Logger not initialized"` as expected.
- Added `NilLog` test helper class to simplify `nil` logger tests.
- Enhanced `ElxApp::Application` with better default logger creation and option validation.
- Updated test suite to ensure robust logging behavior across edge cases.
- Minor RuboCop compliance improvements in test files.

## [0.1.8] - 2025-04-22

- back to **opinionated framework**
- Config has file loader again
- Listener is back for Application to use
- new Display module
- more test

## [0.1.7] - 2025-04-15

- back to simple
- get rid of `thor` gem, focus on `optparser`

## [0.1.6] - 2025-04-14

- add a app_templates/base_app folder with a lot of templates
- add mustache gem requirement
- improve the init command
- lost some features in the meantime?

## [0.1.5] - 2025-04-13

- add a `init` command to create a new CLI application
- add a `add-task` command (not yet used)
- run some initial test, but feel we need a big refactor

## [0.1.4] - 2025-04-11

- switch to rbenv, required ruby version is now 3.2.0
- add an initial `cli` feature
- add `thor` gem
- add `pry` gem (for `bin/console`)

## [0.1.3] - 2025-04-10

- add dotenv gem
- add new `log` feature

## [0.1.2] - 2025-04-09

- update Rakefile for better customized `release` task

## [0.1.1] - 2025-04-09

- Initial configuration of the gem
- Modify Rakefile to release to our private GIT repo
- Add new `listener` feature

## [0.1.0] - 2025-04-09

- Initial setup with `bundle gem elx_app`
