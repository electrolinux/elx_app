# frozen_string_literal: true

# Copyright (c) 2021-2027, didier Belot :)

require "yaml"
require "elx_app"

module ElxApp
  ##
  # Manages configuration for CLI applications,
  # supporting nested keys and file-based settings.
  #
  # @example Loading a config from a YAML file
  #   config = ElxApp::Config.from_file("config.yml")
  #   config.get("foo.bar") # => "baz"
  class Config
    extend PathUtils
    include ConfigKeyNavigation

    attr_reader :settings, :plugins, :raw_settings

    def loaders
      @plugins.filter_map do |key, info|
        sub_config = info[:plugin].sub_config
        [key, sub_config] if sub_config
      end.to_h
    end

    def to_h
      @settings
    end

    def to_raw_h
      deep_copy(@raw_settings)
    end

    VAR_CONFIGFILE = "configfile"

    # Initializes a new Config instance with optional settings and app name.
    #
    # @param settings [Hash] Initial configuration settings (default: {}).
    # @param app [String] Application name (default: derived from $PROGRAM_NAME).
    # @return [Config] A new Config instance.
    def initialize(settings = {}, app: nil)
      @raw_settings = merge_settings(settings)
      @settings = deep_copy(@raw_settings)
      @app = app || File.basename($PROGRAM_NAME, File.extname($PROGRAM_NAME))
      @plugins = {}
      @readers = {}
      register_default_plugins
      resolve_plugins(@settings)
    end

    def merge_settings(settings)
      deep_merge(deep_copy(default_settings), deep_copy(settings || {}))
    end

    # Allow the class to provide it's own default settings
    # @return [Hash] A Hash to be merged with the provided settings argument
    def default_settings
      {}
    end

    def self.from_file(cfg_file, app: nil)
      validate_file_access(cfg_file)
      build_config_from_yaml(cfg_file, app: app)
    end

    def self.create_for_file(filename, app: nil)
      ensure_writable_file(filename)
      new({}, app: app).tap do |cfg|
        cfg.set("configfile", filename)
      end
    end

    class << self
      alias new_from_file create_for_file
    end

    def key?(key)
      keys = key.to_s.split(".")
      current = settings
      keys.each do |k|
        if current.is_a?(Array) && k =~ /\A\d+\z/
          index = k.to_i
          return false unless index < current.length

          current = current[index]
        elsif current.is_a?(Hash)
          return false unless current.key?(k)

          current = current[k]
        else
          return false
        end
      end
      true
    end

    # Retrieves a value for a given key, with an optional default.
    #
    # @param key [String, Symbol] The key to retrieve (supports dot notation, e.g., "foo.bar").
    # @param default [Object, nil] Value to return if key is missing (default: nil).
    # @return [Object, nil] The value or default if key is missing.
    # @raise [InvalidKeyError] If the key cannot be accessed in the settings structure.
    def get(key, default = nil)
      key = normalize_key(key)
      plugin_key = find_plugin_key(key)
      if plugin_key
        plugin_info = @plugins[plugin_key]
        return plugin_info[:plugin].load(key) if key == plugin_key

        base_value = plugin_info[:plugin].load(plugin_key)
        remaining = key.sub("#{plugin_key}.", "")
        keys = remaining.split(".")
        return navigate_keys(keys, base_value, default)

      end
      keys = key.to_s.split(".")
      navigate_keys(keys, settings, default)
    end

    def set(key, value)
      key = normalize_key(key)
      plugin_key = find_plugin_key(key)
      return set_plugin_value(plugin_key, key, value) if plugin_key

      navigate_and_set(key.split("."), settings, value)
      navigate_and_set(key.split("."), @raw_settings, value)
      value
    end

    def delete(key)
      key = normalize_key(key)
      # Check if key is referenced by any vars_loader
      check_var_references(key)

      plugin_key = find_plugin_key(key)
      plugin = @plugins[plugin_key]

      if plugin && key != plugin_key
        # Sub-key deletion: delegate to the plugin so its own source follows,
        # and keep the loader association alive in the main configfile.
        plugin.fetch(:plugin).delete(key)
        delete_key(key.split("."), settings)
      else
        # Whole-key deletion: drop the plugin association, the resolved value
        # and the raw reference.
        @plugins.delete(plugin_key) if plugin
        delete_key(key.split("."), settings)
        delete_key(key.split("."), @raw_settings)
      end
    end

    def write
      raise Error, "Config is missing a valid (writable) '#{VAR_CONFIGFILE}' entry." unless writable_configfile?

      flush_writable_plugins
      begin
        File.write(settings[VAR_CONFIGFILE], YAML.dump(@raw_settings))
      rescue Errno::EACCES => e
        raise FileNotWritableError.new(
          settings[VAR_CONFIGFILE],
          "Cannot write to config file '#{settings[VAR_CONFIGFILE]}': #{e.message}"
        )
      end
    end

    def self.validate_file_access(cfg_file)
      return if file_accessible?(cfg_file)

      raise ConfigFileNotFoundError, "File '#{cfg_file}' not found or unreadable"
    end

    def self.file_accessible?(cfg_file)
      File.exist?(cfg_file) && File.readable?(cfg_file)
    end

    def self.build_config_from_yaml(cfg_file, app: nil)
      data = load_yaml_file(cfg_file)
      data["configfile"] = cfg_file unless data.key?("configfile")
      new(data, app: app)
    rescue Psych::SyntaxError => e
      raise ConfigParseError, "Failed to parse YAML file '#{cfg_file}': #{e.message}"
    end

    def self.load_yaml_file(cfg_file)
      data = YAML.load_file(cfg_file)
      raise ConfigParseError, "Invalid YAML: must be a Hash" unless data.is_a?(Hash)

      data
    end

    private

    def deep_copy(value)
      case value
      when Hash
        value.transform_values { |item| deep_copy(item) }
      when Array
        value.map { |item| deep_copy(item) }
      else
        value
      end
    end

    def deep_merge(base, overrides)
      base.merge(overrides) do |_key, previous, replacement|
        if previous.is_a?(Hash) && replacement.is_a?(Hash)
          deep_merge(previous, replacement)
        else
          replacement
        end
      end
    end

    def set_plugin_value(plugin_key, key, value)
      plugin = @plugins.fetch(plugin_key).fetch(:plugin)
      raise Error, "Plugin key '#{plugin_key}' can't be modified" unless plugin.writable?

      plugin.write(key, value)
      navigate_and_set(key.split("."), settings, value)
      value
    end

    def normalize_key(key)
      normalized = key.to_s
      if normalized.empty? || normalized.start_with?(".") || normalized.end_with?(".") || normalized.include?("..")
        raise InvalidKeyError, "Invalid configuration key: '#{key}'"
      end

      normalized
    end

    def register_default_plugins
      register_plugin(ElxApp::FileLoaderPlugin)
      register_plugin(ElxApp::BuilderPlugin)
      register_plugin(ElxApp::ReaderPlugin)
      register_plugin(ElxApp::VarsLoaderPlugin)
    end

    def register_plugin(plugin_class)
      @registered_plugins ||= {}
      @registered_plugins[plugin_class.prefix] = plugin_class
    end

    def resolve_plugins(hash, prefix = "")
      hash.each do |key, value|
        full_key = prefix.empty? ? key.to_s : "#{prefix}.#{key}"

        if value.is_a?(String)
          plugin_class = find_plugin_for_value(value)
          if plugin_class
            spec = value.sub(plugin_class.prefix, "")
            add_plugin(full_key, plugin_class, spec)
          end
        elsif value.is_a?(Hash)
          resolve_plugins(value, full_key)
        end
      end
    end

    def find_plugin_for_value(value)
      return nil unless value.is_a?(String)

      @registered_plugins.each do |prefix, plugin_class|
        return plugin_class if !prefix.empty? && value.start_with?(prefix)
      end
      nil
    end

    def add_plugin(key, plugin_class, spec)
      plugin = plugin_class.new(spec, self, key)
      @plugins[key] = { plugin: plugin, spec: spec }

      if plugin.replace_in_settings?
        value = plugin.load(key)
        keys = key.to_s.split(".")
        navigate_and_set(keys, settings, value)
      end
      @readers[key] = true unless plugin.writable?
    end

    def find_plugin_key(key)
      found = nil
      @plugins.each_key do |plugin_key|
        if key == plugin_key || key.start_with?("#{plugin_key}.")
          found = plugin_key
          break
        end
      end
      found
    end

    # Persists the resolved value of every writable loader back into its own
    # source, so in-memory changes made through the settings hash survive
    # #write, while the main configfile keeps its raw plugin references.
    #
    # Read-only plugins (readers, builders, vars) are skipped: writing their
    # resolved value back into the main configfile would inline derived
    # content and lose the raw reference.
    def flush_writable_plugins
      @plugins.each do |key, plugin_info|
        plugin = plugin_info[:plugin]
        next unless plugin.replace_in_settings? && plugin.writable?

        current_value = navigate_keys(key.split("."), settings, nil)
        plugin.write(key, current_value)
      end
    end

    def check_var_references(key)
      var_plugins = @plugins.select { |_, info| info[:plugin].is_a?(VarsLoaderPlugin) }
      var_plugins.each do |var_key, info|
        plugin = info[:plugin]
        if plugin.respond_to?(:extract_vars) && plugin.extract_vars.include?(key)
          raise Error, "Cannot delete key '#{key}' as it is referenced by '#{var_key}'"
        end
      end
    end

    def delete_key(keys, hash)
      return nil if keys.empty?

      if keys.length == 1
        hash.delete(keys.first)
      else
        key = keys.shift
        sub_hash = hash[key]
        delete_key(keys, sub_hash) if sub_hash.is_a?(Hash)
      end
    end

    def writable_configfile?
      return false unless settings.key?("configfile")

      filename = settings["configfile"]

      return File.writable?(filename) if File.exist?(filename)

      File.writable?(File.dirname(filename))
    rescue Errno::ENOENT, Errno::ENOTDIR, ArgumentError
      false
    end
  end
end
