# frozen_string_literal: true

require_relative "lib/elx_app/version"

Gem::Specification.new do |spec|
  spec.name = "elx_app"
  spec.version = ElxApp::VERSION
  spec.authors = ["Didier Belot"]
  spec.email = ["electrolinux@gmail.com"]

  spec.summary = "A simple gem to create a CLI application tailored to my needs."
  spec.description = "A small framework for option parsing, YAML configuration, plugins, " \
                     "and reusable Ruby CLI utilities."
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.2.0"

  spec.metadata["allowed_push_host"] = "https://gemstash.oclane.net/private"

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
