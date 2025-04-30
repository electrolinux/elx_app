# frozen_string_literal: true

require "wisper"

require "elx_app/path_utils"

module ElxApp
  #
  # Helper class to update a section of a file between two markers
  #
  class FileSectionUpdater
    include PathUtils
    include Wisper::Publisher

    attr_reader :file_path, :section, :prefix, :begin_marker, :end_marker, :content

    # @param file_path [String] Path to the file to update
    # @param section [String] Name of the section
    # @param marker_prefix [String] Prefix string to insert on marker lines (e.g.'# '')
    # @param content [Array<String>] New content lines to insert between markers
    def initialize(file_path:, section:, prefix: "#", content: [])
      raise ArgumentError, "File path must be specified" if file_path.nil? || file_path.empty?
      raise ArgumentError, "Section must be specified" if section.nil? || section.empty?
      raise ArgumentError, "Prefix must be specified" if prefix.nil? || prefix.empty?

      @file_path    = file_path
      @section      = section
      @prefix       = prefix
      @begin_marker = "#{prefix} BEGIN #{section}"
      @end_marker   = "#{prefix} END #{section}"
      @content      = content
    end

    # Updates the file by replacing the section between markers with new content
    # Calls trigger_section_update if a listener or on_section_update is defined
    # @return [void]
    def update
      ensure_writable_file(file_path)
      current_content = File.exist?(file_path) ? File.readlines(file_path, chomp: true) : []
      new_content = update_content(current_content)
      File.write(file_path, "#{new_content.join("\n")}\n")
    end

    private

    # Updates the content by replacing the section between markers
    # @param current_content [Array<String>] Current lines of the file
    # @return [Array<String>] Updated lines
    def update_content(current_content)
      start_idx = current_content.index(begin_marker)
      end_idx   = current_content.index(end_marker)

      if start_idx && end_idx && start_idx < end_idx
        replace_section(current_content, start_idx, end_idx)
      elsif !start_idx && !end_idx
        current_content + [begin_marker] + content + [end_marker]
      else
        raise Error, "Invalid markers: #{begin_marker} and #{end_marker} must both exist and be in correct order"
      end
    end

    # Replaces the section between markers, using trigger_section_update if defined
    # @param current_content [Array<String>] Current lines of the file
    # @param start_idx [Integer] Index of begin_marker
    # @param end_idx [Integer] Index of end_marker
    # @return [Array<String>] Updated lines
    def replace_section(current_content, start_idx, end_idx)
      existing_content = current_content[start_idx + 1...end_idx]
      broadcast(:before_update, existing_content, content)
      current_content[0...start_idx] + [begin_marker] + content + [end_marker] + current_content[(end_idx + 1)..]
    end
  end
end
