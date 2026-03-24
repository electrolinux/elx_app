# frozen_string_literal: true

require "bundler/gem_tasks"

require "rspec/core/rake_task"
RSpec::Core::RakeTask.new(:spec) do |task|
  task.pattern = "spec/elx_app/**/*_spec.rb"
  task.verbose = false
end

require "rubocop/rake_task"
RuboCop::RakeTask.new do |task|
  files = `git ls-files -z 2>/dev/null`.split("\x0")
  patterns = files.select do |path|
    path.end_with?(".rb") ||
      path.end_with?(".rake") ||
      path.end_with?(".gemspec") ||
      path == "Rakefile"
  end
  task.patterns = patterns if patterns.any?
end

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
