# frozen_string_literal: true

require "spec_helper"

RSpec.describe ElxApp::YamlShow do
  it "raise ArgumentError for invalid YAML" do
    expect do
      described_class.new("---\nfoo: bar: baz\n")
    end.to raise_error(ArgumentError)
  end

  it "raise ArgumentError for empty YAML" do
    expect do
      described_class.new("")
    end.to raise_error(ArgumentError)
  end

  it "display highlighted YAML representation" do
    expect do
      described_class.new(File.read("spec/support/yaml_spec.yml"))
    end.to output(/simple.*Simple string/).to_stdout
  end
end
