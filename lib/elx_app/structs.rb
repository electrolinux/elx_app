# frozen_string_literal: true

require "elx_app"

module ElxApp
  #
  # Some data structures
  #
  module Structs
    # basic Reader Struct
    Reader = Struct.new(:full_key, :filename) do
      def value
        valid = File.exist?(filename) && File.readable?(filename)
        raise ReaderFileNotFoundError, "Reader file '#{filename}' not found or unreadable" unless valid
        File.read(filename).chomp
      end
    end

    # TextReader Struct
    TextReader = Struct.new(:full_key, :filename) do
      def value
        valid = File.exist?(filename) && File.readable?(filename)
        raise TestReaderFileNotFoundError, "TextReader file '#{filename}' not found or unreadable"
        File.read(filename)
      end

      def lines
        value.split("\n")
      end
    end
  end
end