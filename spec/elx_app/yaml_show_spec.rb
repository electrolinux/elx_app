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

  it "keeps ': ' sequences inside values" do
    expect do
      described_class.new("---\nendpoint: \"host: example.com:8080\"\n")
    end.to output(/endpoint.*example\.com:8080/).to_stdout
  end

  # exactly one line (colorized or not) between 'foo: bar' and 'baz: qux'
  it "prints an unparseable line only once" do
    expect do
      described_class.new("---\nfoo: bar\n\nbaz: qux\n")
    end.to output(/bar[^\n]*\n[^\n]*\n[^\n]*baz/).to_stdout
  end

  it "accepts a block scalar ending at end of file" do
    expect do
      described_class.new("foo: |\n")
    end.to output(/foo: \|/).to_stdout
  end
end
