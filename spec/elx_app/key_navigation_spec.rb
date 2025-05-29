# frozen_string_literal: true

require "spec_helper"

RSpec.describe ElxApp::Config do
  let(:config) { described_class.new(settings) }

  describe "#get" do
    context "when everything works out" do
      let(:settings) { { "bar" => "baz" } }

      it "return current value if key found" do
        expect(config.get("bar")).to eq("baz")
      end

      it "return default value if key not found" do
        expect(config.get("baz", "unset")).to eq("unset")
      end

      it "return nil if key not found and no default" do
        expect(config.get("baz")).to be_nil
      end
    end

    context "when accessing an array" do
      let(:settings) { { "rows" => ["One", {"name" => "Two"}] } }

      it "can return an array item" do
        expect(config.get("rows.0")).to eq("One")
      end

      it "can return an array item detail" do
        expect(config.get("rows.1.name")).to eq("Two")
      end
    end

    context "when accessing a scalar value with a nested path" do
      let(:settings) { { "foo" => "bar" } }

      it "raises InvalidKeyError when trying to access a key in a non-container" do
        expect { config.get("foo.bar") }
          .to raise_error(ElxApp::InvalidKeyError, "Cannot access 'bar' in String")
      end
    end
  end

  describe "#set" do
    context "when everything works out" do
      let(:settings) { { "foo" => "bar" } }

      it "set a new key in a hash" do
        config.set("bar", "baz")
        expect(config.get("bar")).to eq("baz")
      end

      it "set a new value for a key in a hash" do
        config.set("foo", "quiz")
        expect(config.get("foo")).to eq("quiz")
      end
    end

    context "when setting a value in an array with a numeric index" do
      let(:settings) { { "foo" => [1, 2, 3] } }

      it "raises InvalidKeyError for numeric index in array" do
        expect { config.set("foo.0.bar", "value") }
          .to raise_error(ElxApp::InvalidKeyError, "Cannot set value in array at index '0' in path 'foo.0'")
      end
    end

    context "when setting a value in an array with a non-numeric key" do
      let(:settings) { { "foo" => [1, 2, 3] } }

      it "raises InvalidKeyError for non-numeric key in array" do
        expect { config.set("foo.invalid.bar", "value") }
          .to raise_error(ElxApp::InvalidKeyError, "Cannot access 'invalid' in Array at path 'foo.invalid'")
      end
    end

    context "when setting a value in a non-container type" do
      let(:settings) { { "foo" => "bar" } }

      it "raises InvalidKeyError for non-container type" do
        expect { config.set("foo.bar.baz", "value") }
          .to raise_error(ElxApp::InvalidKeyError, "Cannot access 'bar' in String at path 'foo.bar'")
      end
    end
  end
end
