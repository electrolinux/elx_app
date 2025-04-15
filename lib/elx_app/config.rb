# frozen_string_literal: true

require "yaml"

module ElxApp
  class Config
    attr_reader :settings

    def initialize(settings = {})
      @settings = settings
    end

    def self.from_file(path)
      return new unless File.exist?(path)
      new(YAML.load_file(path) || {})
    end

    def get(key, default = nil)
      keys = key.to_s.split(".")
      value = keys.reduce(settings) { |h, k| h&.dig(k) } || default
    end

    def set(key, value)
      keys = key.to_s.split(".")
      last = keys.pop
      hash = keys.reduce(settings) { |h, k| h[k] ||= {} }
      hash[last] = value
    end
  end
end
