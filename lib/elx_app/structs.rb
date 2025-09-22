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

    # VarLoader struct
    VarLoader = Struct.new(:full_key, :initial_value, :config) do
      def value
        result = initial_value.dup
        # vars_values.each do |var_name, value|
        #   result.gsub!("\#{#{var_name}}", value)
        # end
        replacements = vars_values.dup
        result.gsub(/\{([a-zA-Z_]\w*)\}/) { replacements[$1].to_s }
      end

      # extract all variable names
      def extract_vars
        initial_value.scan(/\{([a-zA-Z_]\w*)\}/).flatten
      end

      # create a mapping of patterns to replacements
      def vars_values
        extract_vars.each_with_object({}) do |var_name, hash|
          hash["#{var_name}"] = config.get(var_name, "__var_not_found:#{var_name}").to_s
        end
      end
    end
  end
end