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
    output = StringIO.new
    $stdout = output

    begin
      described_class.new(File.read("spec/support/yaml_spec.yml"))
    ensure
      $stdout = STDOUT
    end

    clean_output = output.string.gsub(/\e\[[\d;]*m/, "") # Remove ANSI escape codes
    expect(clean_output).to match(/simple:.*Simple string/)
  end
end
