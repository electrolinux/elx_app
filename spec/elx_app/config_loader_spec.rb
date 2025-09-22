# frozen_string_literal: true

require "fileutils"
require "tmpdir"
require "yaml"
require "spec_helper"
require "elx_app/config_builder"
require "elx_app/config"

# Fake config without @loaders
class CfgNoLoaders
  include ElxApp::ConfigLoader
end

# Fake config without @builders
class CfgNoBuilders < CfgNoLoaders
  def initialize(**args)
    @loaders = {}
    super
  end
end

# Fake config without @readers
class CfgNoReaders < CfgNoBuilders
  def initialize(**args)
    @loaders = {}
    super
  end
end

# Fake config without @vars_loaders
class CfgNoVarsLoaders < CfgNoReaders
  include ElxApp::ConfigLoader
  attr_reader :settings, :loaders, :builders, :vars_loaders
  def initialize(**args)
    @readers = {}
    @builders = {}
    super
  end
end


# Fake config without @settings
class CfgNoSettings < CfgNoVarsLoaders
  def initialize(**args)
    @vars_loaders = {}
    super
  end
end

module ElxApp
  RSpec.describe "ConfigBuilder and Config Integration with ConfigLoader" do
    let(:tmpdir) { Dir.mktmpdir }
    let(:config_loader_file) { File.join(tmpdir, "config_loader.yml") }
    let(:static_file) { File.join(tmpdir, "static_content.yml") }
    let(:dynamic_file) { File.join(tmpdir, "dynamic_content.yml") }
    let(:glob) { "items/*.yml" }
    let(:config_file) { File.join(tmpdir, "config.yml") }
    let(:loader_file) { File.join(tmpdir, "loader.yml") }
    let(:config) { ElxApp::Config.new({ "path" => tmpdir, "configfile" => config_file }) }

    # Creates sample YAML files in items/
    def create_sample_files
      FileUtils.mkdir_p(File.join(tmpdir, "items"))
      (1..3).each do |i|
        File.write(File.join(tmpdir, "items", "item#{i}.yml"), <<~YML)
          ---
          name: item#{i}
          price: #{100 * i}.00
        YML
      end
    end

    # Creates static_content.yml
    def create_static_file
      File.write(static_file, <<~YML)
        ---
        static:
          stringKey: Simple static string
          arrayKey:
            - One
            - Two
            - Three
        configfile: #{static_file}
        path: #{tmpdir}
      YML
    end

    # Creates config_loader.yml with file: and builder: loaders
    def create_loader_config
      File.write(config_loader_file, <<~YML)
        ---
        static: file:static_content.yml
        dynamic: builder:dynamic_content.yml:#{glob}
        configfile: #{config_loader_file}
        path: #{tmpdir}
      YML
    end

    before do
      create_sample_files
      create_static_file
      create_loader_config
      File.write(loader_file, <<~YML)
        ---
        key: value
        path: #{tmpdir}
        configfile: #{loader_file}
      YML
    end

    after do
      FileUtils.rm_rf(tmpdir)
    end

    describe "loading configuration with file: and builder: loaders" do
      it "loads configurations correctly via file: and builder:" do
        config = Config.from_file(config_loader_file)

        # Verify file: loader
        expect(config.get("static.stringKey")).to eq("Simple static string")
        expect(config.get("static.arrayKey")).to be_an(Array)

        # Verify builder: loader
        dynamic = config.get("dynamic")
        expect(dynamic).to be_an(Array)
        expect(dynamic).to all(be_a(Hash))
        expect(dynamic[0]["name"]).to eq("item1")
        expect(dynamic[0]["price"]).to eq(100.0)
        expect(dynamic[1]["name"]).to eq("item2")
        expect(dynamic[1]["price"]).to eq(200.0)
        expect(dynamic[2]["name"]).to eq("item3")
        expect(dynamic[2]["price"]).to eq(300.0)

        # Verify path and configfile
        expect(config.get("path")).to eq(tmpdir)
        expect(config.get("configfile")).to eq(config_loader_file)
      end

      it "accesses nested keys in builder: config" do
        config = Config.from_file(config_loader_file)

        expect(config.get("dynamic.0.name")).to eq("item1")
        expect(config.get("dynamic.1.price")).to eq(200.0)
        expect(config.key?("dynamic.2.name")).to be true
        expect(config.key?("dynamic.2.missing")).to be false
      end

      it "raises an error when setting values in array elements" do
        config = Config.from_file(config_loader_file)

        expect { config.set("static.arrayKey.0.demo", "newValue") }
          .to raise_error(ElxApp::InvalidKeyError, /Cannot set value in array at index '0'/)
        expect(config.get("static.arrayKey.0")).to eq("One")
      end

      it "raises an error when setting an array element" do
        config = Config.from_file(config_loader_file)

        expect { config.set("static.arrayKey.1", "newValue") }
          .to raise_error(ElxApp::InvalidKeyError, /Cannot set '1' in Array at path/)
        expect(config.get("static.arrayKey.1")).to eq("Two")
      end

      it "generates a valid dynamic_content.yml with ConfigBuilder" do
        # Load config to trigger builder:
        Config.from_file(config_loader_file)

        # Verify dynamic_content.yml exists
        expect(File.exist?(dynamic_file)).to be true

        # Verify contents of dynamic_content.yml
        config = Config.from_file(dynamic_file)
        expect(config.get("dynamic")).to be_an(Array)
        expect(config.get("dynamic.0.name")).to eq("item1")
        expect(config.get("path")).to eq(tmpdir)
        expect(config.get("configfile")).to eq(dynamic_file)
      end

      it "creates a new config for a missing config file by default" do
        missing_file = File.join(tmpdir, "missing.yml")
        config = Config.from_file(missing_file)

        expect(config).to be_a(ElxApp::Config)
        expect(config.get("configfile")).to eq(missing_file)
      end

      it "raises an error for a missing config file when must_exist is true" do
        missing_file = File.join(tmpdir, "missing.yml")
        expect { Config.from_file(missing_file, must_exist: true) }
          .to raise_error(ElxApp::ConfigFileNotFoundError, /missing.yml/)
      end

      it "raises an error for invalid YAML" do
        File.write(static_file, "---\ninvalid: yaml: here")
        expect { Config.from_file(config_loader_file) }
          .to raise_error(StandardError, /Failed to parse YAML file/)
      end

      it "raises an error if YAML is not a Hash" do
        File.write(static_file, "---\n- item1\n- item2")
        expect { Config.from_file(config_loader_file) }
          .to raise_error(StandardError, /Invalid YAML: must be a Hash/)
      end
    end

    describe "#initialize" do
      it "raise Error when missing @loaders" do
        expect { CfgNoLoaders.new }.to raise_error(ElxApp::Error, /Missing @loaders/)
      end

      it "raise Error when missing @builders" do
        expect { CfgNoBuilders.new }.to raise_error(ElxApp::Error, /Missing @builders/)
      end

      it "raise Error when missing @builders" do
        expect { CfgNoVarsLoaders.new }.to raise_error(ElxApp::Error, /Missing @vars_loaders/)
      end

      it "raise Error when missing @settings" do
        expect { CfgNoSettings.new }.to raise_error(ElxApp::Error, /Missing @settings/)
      end
    end

    describe "#add_loader" do
      it "raises LoaderFileNotFoundError for non-existent file" do
        expect { config.send(:add_loader, "key", "/non/existent.yml") }
          .to raise_error(ElxApp::LoaderFileNotFoundError, /not found or unreadable/)
      end

      it "raises LoaderKeyNotFoundError for missing key in loader file" do
        File.write(File.join(tmpdir, "empty.yml"), "---\nother: value")
        expect { config.send(:add_loader, "missing", File.join(tmpdir, "empty.yml")) }
          .to raise_error(ElxApp::LoaderKeyNotFoundError, /miss a 'missing' key/)
      end
    end

    describe "#write_loaders" do
      it "writes loader file with updated value" do
        cfg = Config.from_file(config_loader_file)
        new_string = cfg.get("static.stringKey").upcase
        cfg.set("static.stringKey", new_string)
        cfg.write
        expect(YAML.load_file(static_file)["static"]["stringKey"]).to eq(new_string)
      end

    end

    describe "Config.set with builders" do
      it "raise Error when trying to set a builder key" do
        err_msg = "Builder key 'dynamic' can't be modified"
        cfg = Config.from_file(config_loader_file)
        expect { cfg.set("dynamic.test", "testing") }.to raise_error(ElxApp::Error, /#{err_msg}/)
      end
    end

    describe "#overwrite_loader_key_value" do
      it "updates settings with file: prefix" do
        new_settings = { "test" => {} }
        loader_config = ElxApp::Config.from_file(loader_file)
        config.send(:overwrite_loader_key_value, "test.key", loader_config, new_settings)
        expect(new_settings["test"]["key"]).to eq("file:loader.yml")
      end
    end

    describe "#overwrite_builder_key_value" do
      it "updates settings with builder: prefix and glob" do
        new_settings = { "test" => {} }
        loader_config = ElxApp::Config.from_file(loader_file)
        config.instance_variable_set(:@builders,
                                     { "test.key" => { loader: nil, builder: { file: "loader.yml", glob: "*.yml" } } })
        config.send(:overwrite_builder_key_value, "test.key", loader_config, new_settings)
        expect(new_settings["test.key"]).to eq("builder:loader.yml:*.yml")
      end

      it "raises Error for non-builder key" do
        new_settings = { "test" => {} }
        loader_config = ElxApp::Config.from_file(loader_file)
        expect { config.send(:overwrite_builder_key_value, "test.key", loader_config, new_settings) }
          .to raise_error(ElxApp::Error, /Not a builder key/)
      end
    end

    describe "#update_loader_key" do
      it "updates nested key in settings" do
        new_settings = { "test" => {} }
        config.send(:update_loader_key, "test.key", "new_value", new_settings)
        expect(new_settings["test"]["key"]).to eq("new_value")
      end
    end

    describe "#write_loader_from_key" do
      it "writes value back to loader file" do
        config.set("test.key", "updated_value")
        loader_config = ElxApp::Config.from_file(loader_file)
        config.send(:write_loader_from_key, loader_config, "test.key")
        expect(YAML.load_file(loader_file)["key"]).to eq("updated_value")
      end

      it "raises Error for builder key" do
        config.instance_variable_set(:@builders,
                                     { "test.key" => { loader: nil, builder: { file: "loader.yml", glob: "*.yml" } } })
        loader_config = ElxApp::Config.from_file(loader_file)
        expect { config.send(:write_loader_from_key, loader_config, "test.key") }
          .to raise_error(ElxApp::Error, /Not allowed for builder key/)
      end
    end
  end
end
