# frozen_string_literal: true

require_relative "lib/elx_app/version"

Gem::Specification.new do |spec|
  spec.name = "elx_app"
  spec.version = ElxApp::VERSION
  spec.authors = ["Didier Belot"]
  spec.email = ["electrolinux@gmail.com"]

  spec.summary = "A small Ruby framework for command-line applications."
  spec.description = "ElxApp gives Ruby command-line applications a predictable lifecycle, " \
                     "reusable option groups, YAML configuration with file, reader, vars " \
                     "and builder plugins, level-aware formatted output, command execution " \
                     "helpers, and file-generation utilities."
  spec.homepage = "https://github.com/electrolinux/elx_app"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.2.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = "#{spec.homepage}/issues"

  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = File.readlines(File.join(__dir__, "Manifest.txt"), chomp: true).reject(&:empty?)
  spec.bindir = "exe"
  spec.executables = %w[create_app gem_to_markdown update_file_section]
  spec.require_paths = ["lib"]

  spec.add_dependency "dotenv", "~> 3.1.8"
  spec.add_dependency "logger", ">= 1.6"
  spec.add_dependency "mustache", "~> 1.1"
  spec.add_dependency "rainbow", "~> 3.1.1"
  spec.add_dependency "tty-prompt", "~> 0.23"
  spec.add_dependency "wisper", "~> 2.0"
end
