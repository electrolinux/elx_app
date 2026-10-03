# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "fileutils"
require "elx_app/plugins/reader"

RSpec.describe ElxApp::ReaderPlugin do
  let(:tmp_dir) { Dir.mktmpdir }
  let(:read_file) { File.join(tmp_dir, "read.txt") }
  let(:spec) { read_file }
  let(:config) { instance_double(ElxApp::Config) }
  let(:key) { "test.reader" }

  before do
    File.write(read_file, "content\n")
  end

  after do
    FileUtils.rm_rf(tmp_dir)
  end

  describe ".prefix" do
    it "returns 'readfile:'" do
      expect(described_class.prefix).to eq "readfile:"
    end
  end

  describe "#initialize" do
    it "sets filename" do
      plugin = described_class.new(spec, config, key)
      expect(plugin.instance_variable_get(:@filename)).to eq read_file
    end
  end

  describe "#load" do
    let(:plugin) { described_class.new(spec, config, key) }

    it "loads file content" do
      expect(plugin.load(key)).to eq "content"
    end

    it "raises error for sub-keys" do
      expect { plugin.load("#{key}.sub") }.to raise_error(ElxApp::InvalidKeyError, /Reader is leaf/)
    end

    it "raises ReaderFileNotFoundError for missing file" do
      FileUtils.rm(read_file)
      expect { plugin.load(key) }.to raise_error(ElxApp::ReaderPlugin::ReaderFileNotFoundError)
    end
  end

  describe "#write" do
    let(:plugin) { described_class.new(spec, config, key) }

    it "raises error as read-only" do
      expect { plugin.write(key, "value") }.to raise_error(ElxApp::Error, "ReaderPlugin is read-only")
    end
  end

  describe "#replace_in_settings?" do
    it "returns false" do
      plugin = described_class.new(spec, config, key)
      expect(plugin.replace_in_settings?).to be false
    end
  end
end
