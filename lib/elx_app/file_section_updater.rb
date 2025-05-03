# frozen_string_literal: true

require "wisper"

require "elx_app/path_utils"

module ElxApp
  #
  # Helper class to update a section of a file between markers
  #
  class FileSectionUpdater
    include PathUtils
    include Wisper::Publisher

    attr_reader :file_path, :section, :prefix, :begin_marker, :end_marker, :content

    # Initializes a FileSectionUpdater to manage a section of a file between markers.
    #
    # @param file_path [String] Path to the file to update.
    # @param section [String] Name of the section to update.
    # @param prefix [String] Prefix for marker lines (default: "#").
    # @param content [Array<String>] Lines of content to insert between markers (default: []).
    # @raise [ArgumentError] If file_path, section, or prefix is nil or empty.
    # @raise [ArgumentError] If content is not an array of strings.
    # @raise [ArgumentError] If content contains marker lines (# BEGIN section or # END section).
    def initialize(file_path:, section:, prefix: "#", content: [])
      raise ArgumentError, "Content must be an array of strings" unless content.is_a?(Array) && content.all? do |line|
        line.is_a?(String) || (line.respond_to?(:to_s) && line.to_s.match?(/\A[^#].+\z/))
      end

      @file_path = file_path
      @section   = section
      @prefix    = prefix
      @content   = content.map(&:to_s)

      @begin_marker, @end_marker = validate_args
    end

    def validate_args
      raise ArgumentError, "File path must be specified" if file_path.nil? || file_path.empty?
      raise ArgumentError, "Section must be specified" if section.nil? || section.empty?
      raise ArgumentError, "Prefix must be specified" if prefix.nil? || prefix.empty?

      # Validate no markers in content
      begin_marker = "#{prefix} BEGIN #{section}"
      end_marker = "#{prefix} END #{section}"
      raise ArgumentError, "Content cannot contain markers (#{begin_marker} or #{end_marker})" if content.any? do |line|
        line.to_s.match?(/#{Regexp.escape(prefix)} (BEGIN|END) #{Regexp.escape(section)}/)
      end

      [begin_marker, end_marker]
    end

    # Updates the file by replacing the section between markers with new content.
    # Broadcasts :before_update before replacing content and :after_update after writing the file.
    # @return [void]
    def update
      ensure_writable_file(file_path)
      current_content = File.exist?(file_path) ? File.readlines(file_path, chomp: true) : []
      new_content = update_content(current_content)
      File.write(file_path, "#{new_content.join("\n")}\n")
      broadcast(:after_update, { updated_content: new_content, file_path: file_path })
    end

    private

    # Updates the content by replacing the section between markers.
    # @param current_content [Array<String>] Current lines of the file
    # @return [Array<String>] Updated lines
    def update_content(current_content)
      start_idx = current_content.index(begin_marker)
      end_idx   = current_content.index(end_marker)

      event = { existing_content: [], new_content: content.dup, file_path: file_path }
      event[:existing_content] = current_content[start_idx + 1...end_idx] if start_idx && end_idx && start_idx < end_idx
      broadcast(:before_update, event)
      new_content = event[:new_content]

      if start_idx && end_idx && start_idx < end_idx
        replace_section(current_content, start_idx, end_idx, new_content)
      elsif !start_idx && !end_idx
        current_content + [begin_marker] + new_content + [end_marker]
      else
        raise Error, "Invalid markers: #{begin_marker} and #{end_marker} must both exist and be in correct order"
      end
    end

    # Replaces the section between markers, using the provided content.
    # @param current_content [Array<String>] Current lines of the file
    # @param start_idx [Integer] Index of begin_marker
    # @param end_idx [Integer] Index of end_marker
    # @param new_content [Array<String>] Content to insert
    # @return [Array<String>] Updated lines
    def replace_section(current_content, start_idx, end_idx, new_content)
      current_content[0...start_idx] + [begin_marker] + new_content + [end_marker] + current_content[(end_idx + 1)..-1]
    end
  end
end
