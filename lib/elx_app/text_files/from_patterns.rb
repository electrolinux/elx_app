# frozen_string_literal: true

# Copyright (c) 2027, didier Belot :)

require "shellwords"
require "wisper"

require "elx_app"

module ElxApp
  module TextFiles
    # TextFiles::FromPatterns: gather and filter 'text' files using patterns
    #
    module FromPatterns
      # Selects text files matching the specified glob patterns.
      #
      # @param [Array<String>, String] patterns A single glob pattern or array of glob patterns
      # @param [Boolean] deep Whether to search directories recursively (default: false)
      # @return [Array<String>] List of text file paths matching the patterns
      # @raise [NoTextFilesError] If no text files match the provided patterns
      # @example Selecting files from patterns
      #   select_files_from_patterns(["lib/**/*.rb"], deep: true)
      #   # => ["lib/app.rb", "lib/utils.rb"]
      def select_files_from_patterns(patterns, deep: false)
        files = expand_patterns(patterns, deep:)
        raise NoTextFilesError, patterns if files.empty?

        event = { files: files, path: "." }
        broadcast(:selected_files, event)
        event[:files]
      end

      def expand_patterns(patterns, deep:)
        patterns = [patterns] if patterns.is_a?(String)
        patterns.flat_map do |pattern|
          pattern = File.join(pattern, "**/*") if File.directory?(pattern)
          expand_pattern(pattern, deep: deep)
        end.sort.uniq
      end

      def expand_pattern(pattern, deep:)
        logger&.debug "Expanding pattern: #{pattern}"
        glob_flags = deep ? File::FNM_PATHNAME | File::FNM_DOTMATCH : 0
        Dir.glob(pattern, glob_flags).select do |path|
          logger&.info "Processing #{path}"
          if text_file?(path)
            true
          else
            file_result = `file #{Shellwords.shellescape(path)} 2>/dev/null`.chomp
            logger&.info "Skipping '#{path}': not a text file (#{file_result})"
            false
          end
        end
      end
    end
  end
end
