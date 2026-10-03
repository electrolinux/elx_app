# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "fileutils"
require "elx_app/plugins/file_loader"

RSpec.describe ElxApp::FileLoaderPlugin do
  let(:tmp_dir) { Dir.mktmpdir }
  let(:config_file) { File.join(tmp_dir, "main.yml") }
  let(:loader_file) { File.join(tmp_dir, "loader.yml") }
  let(:config) { instance_double(ElxApp::Config, get: config_file) }
  let(:key) { "test.loader" }
  let(:spec) { "loader.yml" }

  before do
    File.write(loader_file, <<~YML)
      ---
      loader:
        foo: bar
        nested:
          baz: qux
    YML
  end

  after do
    FileUtils.rm_rf(tmp_dir)
  end

  describe ".prefix" do
    it "returns 'file:'" do
      expect(described_class.prefix).to eq "file:"
    end
  end

  describe "#initialize" do
    it "raises LoaderFileNotFoundError for non-existent file" do
      expect do
        described_class.new("missing.yml", config, key)
      end.to raise_error(ElxApp::FileLoaderPlugin::LoaderFileNotFoundError)
    end

    it "initializes with valid file" do
      plugin = described_class.new(spec, config, key)
      expect(plugin.instance_variable_get(:@full_path)).to eq loader_file
    end
  end

  describe "#load" do
    let(:plugin) { described_class.new(spec, config, key) }

    it "loads the base key" do
      expect(plugin.load(key)).to eq({ "foo" => "bar", "nested" => { "baz" => "qux" } })
    end

    it "loads nested key" do
      expect(plugin.load("#{key}.nested.baz")).to eq "qux"
    end

    it "raises LoaderKeyNotFoundError for missing base key" do
      File.write(loader_file, "---\nother: value")
      expect { plugin.load(key) }.to raise_error(ElxApp::FileLoaderPlugin::LoaderKeyNotFoundError)
    end

    it "returns nil for missing sub key" do
      expect(plugin.load("#{key}.missing")).to be_nil
    end

    it "raises error for invalid key" do
      expect { plugin.load("invalid") }.to raise_error(ElxApp::InvalidKeyError, /Invalid key for loader/)
    end
  end

  describe "#write" do
    let(:plugin) { described_class.new(spec, config, key) }

    it "writes base key" do
      plugin.write(key, { "new" => "value" })
      loaded = YAML.load_file(loader_file)
      expect(loaded["loader"]).to eq({ "new" => "value" })
    end

    it "writes nested key" do
      plugin.write("#{key}.foo", "updated")
      loaded = YAML.load_file(loader_file)
      expect(loaded["loader"]["foo"]).to eq "updated"
    end

    it "raises error for invalid key" do
      expect { plugin.write("invalid", "value") }.to raise_error(ElxApp::InvalidKeyError, /Invalid key for loader/)
    end
  end

  describe "#replace_in_settings?" do
    it "returns true" do
      plugin = described_class.new(spec, config, key)
      expect(plugin.replace_in_settings?).to be true
    end
  end

  describe "#sub_config" do
    it "returns the loaded config" do
      plugin = described_class.new(spec, config, key)
      expect(plugin.sub_config).to be_a(ElxApp::Config)
      expect(plugin.sub_config.get("loader.foo")).to eq "bar"
    end
  end
end
