# frozen_string_literal: true

require "spec_helper"

RSpec.describe ElxApp::Config do
  let(:config) { described_class.new({"foo" => {"bar" => "baz"}}) }

  describe "#get" do
    it "retrieves nested keys" do
      expect(config.get("foo.bar")).to eq "baz"
    end

    it "returns default for missing keys" do
      expect(config.get("missing", "default")).to eq "default"
    end
  end

  describe "#set" do
    it "sets nested keys" do
      config.set("foo.baz", "qux")
      expect(config.get("foo.baz")).to eq "qux"
    end
  end
end
