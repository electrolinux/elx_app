# frozen_string_literal: true

require "yaml"
require "elx_app/path_utils"
require "elx_app/config_loader"

module ElxApp
  # Module for handling nested key navigation and assignment
  module ConfigKeyNavigation
    private

    def navigate_keys(keys, current, default)
      keys.each do |key|
        next_value = access_key(key, current)
        return default unless next_value

        current = next_value
      end
      current.nil? ? default : current
    end

    def access_key(key, current)
      case current
      when Array
        return unless key.match?(/\A\d+\z/)

        current[key.to_i] if key.to_i < current.length
      when Hash
        current[key] if current.key?(key)
      else
        raise InvalidKeyError, "Cannot access '#{key}' in #{current.class}"
      end
    end

    def navigate_and_set(keys, current, value)
      raise InvalidKeyError, "Cannot write readonly key: '#{keys}'" if @readers.key?(keys)
      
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
