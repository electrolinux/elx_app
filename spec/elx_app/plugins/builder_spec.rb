# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "fileutils"
require "elx_app/plugins/builder"

RSpec.describe ElxApp::BuilderPlugin do
  let(:tmp_dir) { Dir.mktmpdir }
  let(:config_file) { File.join(tmp_dir, "main.yml") }
  let(:built_file) { "built.yml" }
  let(:glob) { "**/*.yml" }
  let(:spec) { "#{built_file}:#{glob}" }
  let(:settings) { { "configfile" => config_file } }
  let(:config) { instance_double(ElxApp::Config, settings: settings) }
  let(:key) { "test.builder" }

  before do
    File.write(config_file, "---")
    File.write(File.join(tmp_dir, "file1.yml"), "---\nkey: value1")
    File.write(File.join(tmp_dir, "file2.yml"), "---\nkey: value2")
  end

  after do
    FileUtils.rm_rf(tmp_dir)
  end

  describe ".prefix" do
    it "returns 'builder:'" do
      expect(described_class.prefix).to eq "builder:"
    end
  end

  describe "#initialize" do
    it "raises error if configfile not defined" do
      config = instance_double(ElxApp::Config, settings: {})
      expect { described_class.new(spec, config, key) }.to raise_error(ElxApp::Error)
    end

    it "sets file and glob" do
      plugin = described_class.new(spec, config, key)
      expect(plugin.instance_variable_get(:@file)).to eq built_file
      expect(plugin.instance_variable_get(:@glob)).to eq glob
    end
  end

  describe "#load" do
    let(:plugin) { described_class.new(spec, config, key) }
    let(:full_path) { File.join(tmp_dir, built_file) }

    it "builds and loads the config" do
      result = plugin.load(key)
      expect(result).to eq({ "file1" => { "key" => "value1" }, "file2" => { "key" => "value2" } })
      expect(File.exist?(full_path)).to be true
    end

    it "raises error for sub-keys" do
      expect { plugin.load("#{key}.sub") }.to raise_error(RuntimeError, /Builder is leaf/)
    end

    it "raises error if no files match glob" do
      FileUtils.rm_rf(File.join(tmp_dir, "file1.yml"))
      FileUtils.rm_rf(File.join(tmp_dir, "file2.yml"))
      expect { plugin.load(key) }.to raise_error(ElxApp::Error, /Glob .* yielded no files/)
    end
  end

  describe "#write" do
    let(:plugin) { described_class.new(spec, config, key) }

    it "raises error as read-only" do
      expect { plugin.write(key, "value") }.to raise_error(ElxApp::Error, "BuilderPlugin is read-only")
    end
  end

  describe "#replace_in_settings?" do
    it "returns true" do
      plugin = described_class.new(spec, config, key)
      expect(plugin.replace_in_settings?).to be true
    end
  end
end
