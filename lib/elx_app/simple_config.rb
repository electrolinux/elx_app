# frozen_string_literal: true

require "yaml"

require "elx_app/pathutils"

module ElxApp
  #
  # Manage simple configuration with YAML files
  #
  class SimpleConfig
    class << self
      include PathUtils
    end

    attr_reader :settings, :app

    def initialize(settings = {}, app: nil)
      @settings = settings
      @app = app || "elx_app"
    end

    def self.from_file(path)
      raise PathDoesNotExistError, path unless File.exist?(path)

      data = YAML.load_file(path)
      raise "Invalid YAML: must be a Hash or Array" unless data.is_a?(Hash) || data.is_a?(Array)

      new(data).tap do |cfg|
        cfg.set("path", File.dirname(path)) unless cfg.key?("path")
        cfg.set("configfile", path) unless cfg.key?("configfile")
      end
    end

    def self.from_default_file(app_name = "haconfig")
      from_file(File.join(configure_config_path, "#{app_name}.yml"))
    end

    def key?(option)
      return recursive_key?(option, settings) if option.include?(".")

      settings.key?(option.to_s)
    end

    def get(option, default = nil)
      return recursive_get(option, settings, default) if option.include?(".")

      key = option.to_s
      settings.key?(key) ? settings[key] : default
    end

    def set(option, value)
      return recursive_set(settings, option, value) if option.include?(".")

      settings[option.to_s] = value
    end

    def recursive_key?(option, values)
      opt, rest = option.split(".", 2)
      return values.key?(opt) if rest.nil?
      return recursive_key?(rest, values[opt]) if rest
    end

    def recursive_get(option, values, default)
      opt, rest = option.split(".", 2)
      return values[opt] if values.key?(opt) && rest.nil?

      recursive_get(rest, values[opt], default) if rest && values.key?(opt)
    end

    def recursive_set(parent, option, value)
      opt, rest = option.split(".", 2)
      return parent[opt] = value if rest.nil?

      parent[opt] = {} unless parent.key?(opt)
      recursive_set(parent[opt], rest, value)
    end

    def method_missing(name, *args)
      string_name = name.to_s
      return super unless string_name =~ /^(get_|set_)\w+/

      option = string_name.sub(/^(get_|set_)/, "").to_s
      meth = string_name.sub(/_#{option}/, "")
      return set_method(option, args) if meth == "set"
      return get(option) if settings.key?(option)
      return nil if args.empty?

      args.length == 1 ? args[0] : args
    end

    def respond_to_missing?(method_name, include_private = false)
      method_name.to_s.match?(/^(get_|set_)\w+/) || super
    end

    def writable_configfile?
      return false unless settings.key?("configfile")

      File.writable?(settings["configfile"])
    end

    def write
      raise "Config is missing a valid 'configfile' entry." unless writable_configfile?

      File.write(settings["configfile"], YAML.dump(settings))
    end
  end
end