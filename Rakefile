# frozen_string_literal: true

require "bundler/gem_tasks"

# Override the default release task to skip pushing to RubyGems
Rake::Task["release"].clear
task :release do
  puts "Releasing gem version #{ElxApp::VERSION} to Git repository only..."
  Rake::Task["release:guard_clean"].invoke
  Rake::Task["release:create_tag"].invoke
  Rake::Task["release:push"].invoke
  puts "Released version #{ElxApp::VERSION} to Git repository."
end

require "rspec/core/rake_task"
RSpec::Core::RakeTask.new(:spec)

require "rubocop/rake_task"
RuboCop::RakeTask.new

task default: %i[spec rubocop]
