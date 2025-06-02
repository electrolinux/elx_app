# frozen_string_literal: true

require "bundler/gem_tasks"

# Prevent pushing to RubyGems.org by overriding the gem push task
Rake::Task["release:rubygem_push"].clear
desc "Overrides the default release:rubygem_push task to prevent public gem releases"
task "release:rubygem_push" do
  puts "Skipping RubyGems push (private gem release)"
end

# Customize the release task to add your message
desc "Overrides the default release task to prevent public gem releases"
task :release do
  puts "Releasing gem version #{ElxApp::VERSION} to Git repository only..."
  Rake::Task["release"].invoke
  puts "Released version #{ElxApp::VERSION} to Git repository."
end

require "rspec/core/rake_task"
RSpec::Core::RakeTask.new(:spec) do |task|
  task.pattern = ["spec/elx_app_spec.rb", "spec/elx_app/**/*_spec.rb"]
  task.verbose = false
end

require "rubocop/rake_task"
RuboCop::RakeTask.new

require "yard"
YARD::Rake::YardocTask.new(:doc) do |task|
  task.options = ["--verbose"] # Display verbose output for debugging
end

desc "Generate YARD documentation"
task :doc do
  puts "Generating YARD documentation..."
  Rake::Task["doc"].invoke
  puts "Documentation generated in 'docs/' directory."
end

# task default: %i[spec rubocop doc] # Uncomment to include doc in default task
task default: %i[spec rubocop]
