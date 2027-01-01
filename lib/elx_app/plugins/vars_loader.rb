# frozen_string_literal: true

# Copyright (c) 2025-2027, didier Belot :)

require "elx_app/plugin"

module ElxApp
  ##
  # VarsLoaderPlugin: extrapolate vars in `Hello {name}` construct
  #
  class VarsLoaderPlugin < Plugin
    def self.prefix
      "vars:"
    end

    attr_reader :initial_value, :vars

    def initialize(spec, config, key)
      super
      @initial_value = spec
      @vars = extract_vars_from_string(spec)
    end

    def load(full_key)
      raise InvalidKeyError, "VarsLoader is leaf, no sub-keys: #{full_key}" unless full_key == @key

      value = @initial_value.dup
      unresolved = []
      @vars.each do |var|
        var_value = @config.get(var)
        if var_value.nil?
          unresolved << var
        else
          value.gsub!("{#{var}}", var_value.to_s)
        end
      end
      raise PluginError, "Unresolved variables in #{@key}: #{unresolved.join(", ")}" if unresolved.any?

      value
    end

    def write(full_key, _value)
      raise InvalidKeyError, "VarsLoader is leaf, no sub-keys: #{full_key}" unless full_key == @key

      self.class.prefix + @initial_value
    end

    def extract_vars
      @vars
    end

    def vars_values
      @vars.to_h { |var| [var, @config.get(var)] }
    end

    def value
      load(@key)
    end

    def replace_in_settings?
      true
    end

    private

    def extract_vars_from_string(str)
      # initial pattern, flawed (allow vars to end with a dot)
      # str.scan(/\{([a-zA-Z_][a-zA-Z0-9_\.]*)\}/).flatten.uniq

      # more explicit and correct method:
      # str.scan(/\{([a-zA-Z_][a-zA-Z0-9_\.]*)\}/)
      #     .flatten
      #     .uniq
      #     .reject { |match| match.end_with?('.') }

      # using negative lookahead, finally :)
      str.scan(/\{([a-zA-Z_][a-zA-Z0-9_]*\.?[a-zA-Z0-9_]+)\}/).flatten.uniq
    end
  end
end
