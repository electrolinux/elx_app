# frozen_string_literal: true

# Copyright (c) 2027, didier Belot :)

require "logger"
require "shellwords"
require "wisper"

require "elx_app"

module ElxApp
  module TextFiles
    # TextFiles::FromGit: gather and filter 'text' files using `git ls-files`
    #
    module FromGit
      # Selects text files tracked by Git in the specified path.
      #
      # This method executes a Git command to list files, filters them to include only text files,
      # and broadcasts an event with the selected files.
      #
      # @param [String] path The directory path to run the Git command in
      # @param [String] cmd The Git command to list files (default: "git ls-files")
      # @param [Logger, nil] logger Optional logger for debugging information
      # @return [Array<String>] List of text file paths tracked by Git
      # @raise [NoTextFilesError] If no text files are found in the Git listing
      # @example Selecting files from Git
      #   select_files_from_git("/path/to/repo")
      #   # => ["lib/app.rb", "src/style.css"]
      def select_files_from_git(path, cmd: "git ls-files", logger: nil)
        files = list_and_filter_files(path, cmd:, logger:)
        # pp files; exit 0
        raise NoTextFilesError.new([], "No text files found in Git repository at #{path}") if files.empty?

        event = { files: files, path: path }
        broadcast(:selected_files, event)
        event[:files]
      end

      # Lists all files using the specified Git command and filters to text files.
      #
      # Changes directory to the given path, runs the command, and then selects text files.
      #
      # @param [String] path The directory to change to
      # @param [String] cmd The Git command to execute
      # @param [Logger, nil] logger Optional logger
      # @return [Array<String>] Filtered list of text files
      def list_and_filter_files(path, cmd:, logger:)
        cli = Cli.new(logger: logger)
        git_files = nil
        Dir.chdir(path) do |_|
          git_files = cli.run(cmd).lines(chomp: true)
        end
        select_text_files(path, git_files, logger: logger)
      end

      # Filters the given list of Git files to include only text files.
      #
      # Uses the `file` command to determine if a file is text-based.
      #
      # @param [String] path The base path for chdir
      # @param [Array<String>] git_files List of files from Git
      # @param [Logger, nil] logger Optional logger for skipping messages
      # @return [Array<String>] List of text files
      def select_text_files(path, git_files, logger:)
        Dir.chdir(path) do |_|
          git_files.select do |filepath|
            logger&.info "Processing #{filepath}"
            if text_file?(filepath)
              true
            else
              file_result = `file #{Shellwords.shellescape(filepath)} 2>/dev/null`.chomp
              logger&.info "Skipping '#{filepath}': not a text file (#{file_result})"
              false
            end
          end
        end
      end
    end
  end
end
