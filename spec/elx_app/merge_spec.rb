# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Settings Merge" do
  let(:defaults) { { "instance" => "default_instance" } }
  let(:settings) { { "instance" => "settings_instance" } }

  describe "merging configuration hashes" do
    context "when both defaults and settings are provided" do
      it "returns settings overriding defaults" do
        result = defaults&.merge(settings || {}) || {}
        expect(result).to eq({ "instance" => "settings_instance" })
      end
    end

    context "when settings is nil" do
      let(:settings) { nil }

      it "falls back to defaults" do
        result = defaults&.merge(settings || {}) || {}
        expect(result).to eq({ "instance" => "default_instance" })
      end
    end

    context "when both defaults and settings are nil" do
      let(:defaults) { nil }
      let(:settings) { nil }

      it "returns an empty hash" do
        result = defaults&.merge(settings || {}) || {}
        expect(result).to eq({})
      end
    end
  end
end
