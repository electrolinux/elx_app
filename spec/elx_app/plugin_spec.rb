# frozen_string_literal: true

require "spec_helper"

RSpec.describe ElxApp::Plugin do
  describe ".prefix" do
    it "requires subclasses to define prefix" do
      subclass = Class.new(described_class)
      expect { subclass.prefix }.to raise_error(NotImplementedError, "Subclasses must define their prefix")
    end
  end

  describe ".matches?" do
    let(:subclass) { Class.new(described_class) { def self.prefix = "test:" } }

    it "matches values with prefix" do
      expect(subclass.matches?("test:something")).to be true
    end

    it "does not match without prefix" do
      expect(subclass.matches?("something")).to be false
    end

    it "does not match non-string values" do
      expect(subclass.matches?(123)).to be false
    end
  end

  describe "#initialize" do
    let(:subclass) { Class.new(described_class) { def self.prefix = "test:" } }
    let(:config) { instance_double(ElxApp::Config) }
    let(:key) { "some.key" }

    it "sets spec, config, and key" do
      plugin = subclass.new("spec_value", config, key)
      expect(plugin.instance_variable_get(:@spec)).to eq "spec_value"
      expect(plugin.instance_variable_get(:@config)).to eq config
      expect(plugin.instance_variable_get(:@key)).to eq key
    end
  end

  describe "#load" do
    it "requires subclasses to implement load" do
      plugin = described_class.new("spec", instance_double(ElxApp::Config))
      expect { plugin.load("key") }.to raise_error(NotImplementedError, "Subclasses must implement load")
    end
  end

  describe "#write" do
    it "requires subclasses to implement write" do
      plugin = described_class.new("spec", instance_double(ElxApp::Config))
      expect do
        plugin.write("key",
                     "value")
      end.to raise_error(NotImplementedError, "Subclasses must implement write (or raise if read-only)")
    end
  end

  describe "#delete" do
    it "refuses deletion on read-only plugins" do
      plugin = described_class.new("spec", instance_double(ElxApp::Config))
      expect { plugin.delete("key") }
        .to raise_error(ElxApp::Error, "ElxApp::Plugin is read-only")
    end

    it "requires writable subclasses to implement delete" do
      writable = Class.new(described_class) do
        def self.prefix = "test:"

        def writable? = true
      end
      expect { writable.new("spec", instance_double(ElxApp::Config)).delete("key") }
        .to raise_error(NotImplementedError, "Subclasses must implement delete")
    end
  end

  describe "#validate" do
    it "has an optional validate method" do
      plugin = described_class.new("spec", instance_double(ElxApp::Config))
      expect { plugin.validate }.not_to raise_error
    end
  end

  describe "capabilities" do
    let(:plugin) { described_class.new("spec", instance_double(ElxApp::Config)) }

    it "is read-only and has no nested config by default" do
      expect(plugin.writable?).to be false
      expect(plugin.sub_config).to be_nil
    end
  end
end
