# frozen_string_literal: true

# Copyright (c) 2025-2027, didier Belot :)

require "yaml"
require "elx_app"

module ElxApp
  ##
  # Module for handling nested key navigation and assignment
  #
  module ConfigKeyNavigation
    MISSING = Object.new.freeze

    private

    def navigate_keys(keys, current, default)
      keys.each do |key|
        next_value = access_key(key, current)
        return default if next_value.equal?(MISSING)

        current = next_value
      end
      current
    end

    def access_key(key, current)
      case current
      when Array
        return MISSING unless key.match?(/\A\d+\z/)

        current.fetch(key.to_i, MISSING)
      when Hash
        current.fetch(key, MISSING)
      else
        raise InvalidKeyError, "Cannot access '#{key}' in #{current.class}"
      end
    end

    def navigate_and_set(keys, current, value)
      last_key = keys.pop
      keys.each do |key|
        current = access_or_create_container(key, current, keys.join("."))
      end
      validate_hash_container(current, last_key, keys.join("."))
      current[last_key] = value
    end

    def access_or_create_container(key, current, full_key)
      case current
      when Array
        if key.match?(/\A\d+\z/)
          raise InvalidKeyError,
                "Cannot set value in array at index '#{key}' in path '#{full_key}'"
        end

        raise InvalidKeyError, "Cannot access '#{key}' in #{current.class} at path '#{full_key}'"
      when Hash
        current[key] ||= {}
      else
        raise InvalidKeyError, "Cannot access '#{key}' in #{current.class} at path '#{full_key}'"
      end
    end

    def validate_hash_container(current, key, full_key)
      return if current.is_a?(Hash)

      raise InvalidKeyError, "Cannot set '#{key}' in #{current.class} at path '#{full_key}'"
    end
  end
end
