# frozen_string_literal: true

module ElxApp
  module Commands
    # Command to add a new task to a CLI application
    module AddTask
      def self.included(base)
        base.class_eval do
          desc "add-task TASK_NAME", "Add a new task to the CLI app"
          def add_task(task_name)
            with_logging("Adding new task '#{task_name}'", "info") do
              # Infer app_name from the current directory
              app_dir = Dir.pwd.split("/").last
              app_name = app_dir
              app_module = app_name.split(/[-_]/).map(&:capitalize).join
              cli_file = "lib/#{app_name}/cli.rb"

              unless File.exist?(cli_file)
                @logger.error("CLI file not found: #{cli_file}")
                raise "Run this command from the root of a CLI app directory created with 'init'"
              end

              # Read the existing CLI file
              cli_content = File.read(cli_file)
              unless cli_content.include?("class Cli < ElxApp::BaseApp")
                @logger.error("Invalid CLI file: must define a class inheriting from ElxApp::BaseApp")
                raise "Invalid CLI file: #{cli_file}"
              end

              # Find the end of the class definition and insert the new task
              new_task = <<~TASK
                desc "#{task_name}", "Run the #{task_name} task"
                def #{task_name}
                  say "Running #{task_name} task for #{app_module} CLI!"
                end
              TASK

              # Insert the new task before the last 'end' of the class
              lines = cli_content.lines
              class_end_index = lines.rindex { |line| line.strip == "end" && !lines[0...lines.index(line)].join.include?("no_commands") }
              lines.insert(class_end_index, new_task)
              File.write(cli_file, lines.join)

              say "Added task '#{task_name}' to #{cli_file}", :green
            end
          end
        end
      end
    end
  end
end
