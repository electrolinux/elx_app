# frozen_string_literal: true

require "spec_helper"
require "elx_app/plugins/vars_loader"

RSpec.describe ElxApp::VarsLoaderPlugin do
  let(:config) { instance_double(ElxApp::Config) }
  let(:key) { "test.vars" }
  let(:spec) { "Hello {name} from {place}" }
  let(:plugin) { described_class.new(spec, config, key) }

  before do
    allow(config).to receive(:get).with("name").and_return("World")
    allow(config).to receive(:get).with("place").and_return("Earth")
  end

  describe ".prefix" do
    it "returns 'vars:'" do
      expect(described_class.prefix).to eq "vars:"
    end
  end

  describe "#initialize" do
    it "extracts vars from spec" do
      expect(plugin.vars).to eq %w[name place]
    end
  end

  describe "#load" do
    it "interpolates vars" do
      expect(plugin.load(key)).to eq "Hello World from Earth"
    end

    it "raises for unresolved vars" do
      allow(config).to receive(:get).with("place").and_return(nil)
      expect { plugin.load(key) }.to raise_error(ElxApp::PluginError, /Unresolved variables/)
    end

    it "raises for sub-keys" do
      expect { plugin.load("#{key}.sub") }.to raise_error(ElxApp::InvalidKeyError, /VarsLoader is leaf/)
    end
  end

  describe "#write" do
    it "returns prefixed initial value" do
      expect(plugin.write(key, "ignored")).to eq "vars:Hello {name} from {place}"
    end

    it "raises for sub-keys" do
      expect { plugin.write("#{key}.sub", "value") }.to raise_error(ElxApp::InvalidKeyError, /VarsLoader is leaf/)
    end
  end

  describe "#extract_vars" do
    it "returns unique vars" do
      expect(plugin.extract_vars).to eq %w[name place]
    end
  end

  describe "#vars_values" do
    it "returns hash of vars and values" do
      expect(plugin.vars_values).to eq({ "name" => "World", "place" => "Earth" })
    end
  end

  describe "#value" do
    it "calls load" do
      expect(plugin.value).to eq "Hello World from Earth"
    end
  end

  describe "#replace_in_settings?" do
    it "returns true" do
      expect(plugin.replace_in_settings?).to be true
    end
  end
end
