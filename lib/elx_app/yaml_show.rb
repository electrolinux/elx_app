# frozen_string_literal: true

# Copyright (c) 2022-2025, didier Belot :)

require "rainbow"
require "yaml"

module ElxApp
  #
  # Display highlighted YAML output
  #
  class YamlShow
    START     = 1
    COMMENT   = 2
    MULTI     = 3
    KEY       = 4
    KEY_VALUE = 5
    VALUE     = 6
    NO_MATCH  = 7

    attr_accessor :lines
    attr_reader :tokens, :colors

    def initialize(raw_yaml)
      ensure_valid_yaml(raw_yaml)
      @lines  = raw_yaml.split("\n")
      @tokens = []
      @colors = init_colors
      parse
      show
    end

    def init_colors
      {
        START => :red,
        COMMENT => :gray,
        KEY => :orange,
        VALUE => :green,
        NO_MATCH => :red
      }
    end

    def show
      @tokens.each do |token|
        type = token[:type]
        simple = [START, COMMENT, KEY, VALUE, NO_MATCH].include?(type)
        display_token(token[:value], type) if simple

        display_key_value(token) if type == KEY_VALUE
        display_multi(token) if type == MULTI
        puts Rainbow(token[:value]).red.bright if type == NO_MATCH
      end
    end

    def display_token(text, type)
      puts Rainbow(text).color(colors[type])
    end

    def display_key_value(token)
      puts format("%<k>s: %<v>s", k: Rainbow(token[:key]).orange, v: Rainbow(token[:value]).green)
    end

    def display_multi(token)
      puts Rainbow(token[:value]).orange
      token[:values].each { |text| puts Rainbow(text).green }
    end

    def parse
      line = lines.shift
      until line.nil?
        parse_line line
        line = lines.shift
      end
    end

    def parse_line(line)
      return tokens.push({ type: START, value: line }) if line == "---"
      return tokens.push({ type: COMMENT, value: line }) if line.start_with?("#")
      return parse_multiline(line) if line.end_with?("|")

      parse_single_line(line)
    end

    def parse_multiline(text)
      line = lines.shift
      indent = line_indent(line)
      values = parse_end_multiline(line, indent)
      tokens.push({ type: MULTI, value: text, values: values })
    end

    def parse_end_multiline(line, indent)
      values = [line]
      line = lines.shift
      while line && line_indent(line) == indent
        values.push(line)
        line = lines.shift
      end
      values
    end

    def parse_single_line(text)
      return tokens.push({ type: KEY, value: text }) if text.end_with?(":")
      return parse_key_value(text) if text.match(/: .+/)
      return tokens.push({ type: VALUE, value: text }) if text.match(/^\s*(?:-\s+)?.+/)

      tokens.push({ type: NO_MATCH, value: text })
    end

    def parse_key_value(text)
      key, value = text.split(": ")
      tokens.push({ type: KEY_VALUE, key: key, value: value })
    end

    def line_indent(text)
      match = text.match(/^(?<indent>\s*(?:-\s+)?)/)
      match ? match["indent"] : ""
    end

    def ensure_valid_yaml(raw)
      raise ArgumentError, "Missing content" if raw.nil? || raw.empty?

      YAML.safe_load(raw)
    rescue Psych::SyntaxError => e
      raise ArgumentError, "Invalid YAML: #{e.message}"
    end
  end
end
