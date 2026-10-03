# frozen_string_literal: true

unless ENV["DISABLE_SIMPLECOV"]
  require "simplecov"
  require "simplecov-console"

  SimpleCov.start do
    add_filter "/spec/" # Ignore spec files
    minimum_coverage 90 # Aims at 90 % coverage
    formatter SimpleCov::Formatter::MultiFormatter.new([
      SimpleCov::Formatter::HTMLFormatter,
      SimpleCov::Formatter::Console
    ])
  end
end

require "bundler/setup"
require "dotenv"
require "elx_app"

Dotenv.load("spec/.env.test")

# Load shared test helpers (spec/support/**/*.rb)
Dir[File.expand_path("support/**/*.rb", __dir__)].each { |file| require file }

RSpec.configure do |config|
  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = ".rspec_status"

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!

  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
    expectations.syntax = :expect
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.shared_context_metadata_behavior = :apply_to_host_groups
end
