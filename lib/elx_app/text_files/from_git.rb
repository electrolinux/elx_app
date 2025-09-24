# frozen_string_literal: true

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
      # @param [String] path The directory path to run the Git command in
      # @param [String] cmd The Git command to list files (default: "git ls-files")
      # @param [Logger, nil] logger Optional logger for debugging
      # @return [Array<String>] List of text file paths tracked by Git
      # @raise [NoTextFilesError] If no text files are found in the Git listing
      # @example Selecting files from Git
      #   select_files_from_git("/path/to/repo")
      #   # => ["lib/app.rb", "src/style.css"]
      def select_files_from_git(path, cmd: "git ls-files", logger: nil)
        files = list_and_filter_files(path, cmd:, logger:)
        # pp files; exit 0
        raise NoTextFilesError, patterns if files.empty?

        event = { files: files, path: path }
        broadcast(:selected_files, event)
        event[:files]
      end

      def list_and_filter_files(path, cmd:, logger:)
        logger ||= Logger.new("log/text_files_from_git.log")
        cli = Cli.new(logger: logger)
        git_files = nil
        Dir.chdir(path) do |_|
          git_files = cli.run(cmd).lines(chomp: true)
        end
        select_text_files(path, git_files, logger: logger)
      end

      def select_text_files(path, git_files, logger:)
        Dir.chdir(path) do |_|
          git_files.select do |filepath|
            logger.info "Processing #{filepath}"
            if text_file?(filepath)
              true
            else
              file_result = `file #{Shellwords.shellescape(filepath)} 2>/dev/null`.chomp
              logger.info "Skipping '#{filepath}': not a text file (#{file_result})"
              false
            end
          end
        end
      end
    end
  end
end
