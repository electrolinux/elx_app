# frozen_string_literal: true

# Copyright (c) 2025, didier Belot :)

require "shellwords"
require "wisper"

require "elx_app"
require "elx_app/text_files/from_git"
require "elx_app/text_files/from_patterns"

module ElxApp
  ##
  # TextFiles: gather and filter 'text' files by language
  #
  # @example Gathering text files from glob
  #   gather_files_from_patterns(["exe/**/*", "lib/**/*.rb"])
  #   @files_languages.each { |file, lang| puts "#{file}: #{lang}"" }
  #
  module TextFiles
    include Wisper::Publisher
    include FromGit
    include FromPatterns

    attr_reader :files, :files_language

    EXTENSION_TO_LANGUAGE = {
      ".css"     => "css",
      ".csv"     => "csv",
      ".gemspec" => "ruby",
      ".ini"     => "ini",
      ".js"      => "javascript",
      ".json"    => "json",
      ".md"      => "markdown",
      ".php"     => "php",
      ".py"      => "python",
      ".rb"      => "ruby",
      ".sass"    => "sass",
      ".scss"    => "scss",
      ".sh"      => "bash",
      ".txt"     => "text",
      ".yaml"    => "yaml",
      ".yml"     => "yaml"
    }.freeze

    FILE_OUTPUT_TO_LANGUAGE = {
      /Bourne-Again shell script/i => "bash",
      /Perl script/i               => "perl",
      /PHP script/i                => "PHP",
      /POSIX shell script/i        => "sh",
      /Python script/i             => "python",
      /Ruby script/i               => "ruby",
      /UTF-8 Unicode text/i        => "text"
    }.freeze

    FILENAME_TO_LANGUAGE = {
      /(Gemfile|Rakefile)$/ => "ruby",
      /(\.env|\.env\.*)$/   => "shell",
      /\.htaccess$/         => "apache"
    }.freeze

    # Gathers text files matching the specified glob patterns and organizes them by programming language.
    #
    # @param [Array<String>, String] patterns A single glob pattern or array of glob patterns (e.g., "*.rb", "exe/**/*")
    # @param [Boolean] deep Whether to search directories recursively (default: false)
    # @return [Hash{String => String}] A hash mapping file paths to their detected programming languages
    # @raise [NoTextFilesError] If no text files match the provided patterns
    # @note Modifies the `@files` and `@files_language` instance variables
    # @example Gathering files from specific patterns
    #   gather_files_from_patterns(["exe/**/*", "lib/**/*.rb"], deep: true)
    #   # => { "exe/script.rb" => "ruby", "lib/app.js" => "javascript" }
    def gather_files_from_patterns(patterns, deep: false)
      @files = select_files_from_patterns(patterns, deep: deep)
      files_by_language
    end

    # Gathers text files tracked by Git in the specified path and organizes them by programming language.
    #
    # @param [String] path The directory path to run the Git command in
    # @param [String] cmd The Git command to list files (default: "git ls-files")
    # @param [Logger, nil] logger Optional logger for debugging
    # @return [Hash{String => String}] A hash mapping file paths to their detected programming languages
    # @raise [NoTextFilesError] If no text files are found in the Git listing
    # @note Modifies the `@files` and `@files_language` instance variables
    # @example Gathering files from Git
    #   gather_files_from_git("/path/to/repo")
    #   # => { "lib/app.rb" => "ruby", "src/style.css" => "css" }
    def gather_files_from_git(path, cmd: "git ls-files", logger: nil)
      @files = select_files_from_git(path, cmd:, logger:)
      files_by_language(path)
    end

    def files_by_language(path = nil)
      @files_language = {}
      @files.each do |file|
        filepath = path.nil? ? file : File.join(path, file)
        @files_language[file] = detect_language(filepath)
      end
    end

    def text_file?(path)
      return false unless File.file?(path) && File.readable?(path)

      file_output = `file #{Shellwords.shellescape(path)} 2>/dev/null`.chomp
      file_output.match?(/text/i)
    end

    def detect_language(path)
      ext = File.extname(path).downcase
      language_from_name(path) ||
        language_from_extension(ext) ||
        language_from_file(path) || "text"
    end

    def language_from_name(path)
      found = nil
      FILENAME_TO_LANGUAGE.each do |regex, lang|
        found = lang if path.match?(regex)
      end
      found
    end

    def language_from_extension(ext)
      EXTENSION_TO_LANGUAGE[ext] if EXTENSION_TO_LANGUAGE.key?(ext)
    end

    def language_from_file(path)
      file_output = `file #{Shellwords.shellescape(path)} 2>/dev/null`.chomp
      found = nil
      FILE_OUTPUT_TO_LANGUAGE.each do |regex, lang|
        found = lang if file_output.match?(regex)
      end
      found
    end

    def check_file_command
      system("file --version >/dev/null 2>&1") or raise FileCommandError
    end
  end
end

# Helper for testing ElxApp::TextFiles module
class TfDemo
  include ElxApp::TextFiles
  attr_reader :logger
end
