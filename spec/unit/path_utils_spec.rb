# frozen_string_literal: true

require "spec_helper"
require "tmpdir"

RSpec.describe ElxApp::PathUtils do
  let(:klass) do
    Class.new do
      include ElxApp::PathUtils
    end
  end
  let(:instance) { klass.new }

  describe "#ensure_writable_path" do
    it "creates a path if required" do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "test_writable")
        expect(instance.ensure_writable_path(path)).to eq path
      end
    end

    it "ensure the path is writable" do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "test_writable2")
        instance.ensure_writable_path(path)
        expect(File.writable?(path)).to be true
      end
    end
  end

  describe "#ensure_readable_path" do
    it "create readable path if required" do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "test_readable")
        expect(instance.ensure_readable_path(path)).to eq path
      end
    end

    it "ensure the path is readable" do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "test_readable2")
        instance.ensure_readable_path(path)
        expect(File.readable?(path)).to be true
      end
    end
  end

  describe "#config_path" do
    context "when env BASE_PATH exist" do
      it "return the defined ENV['BASE_PATH']" do
        env_path = ENV.fetch("BASE_PATH")
        expect(instance.config_path("spec")).to include(env_path)
      end
    end
  end

  describe "#log_path" do
    context "when env LOG_PATH exist" do
      it "return the defined ENV['LOG_PATH']" do
        env_path = ENV.fetch("LOG_PATH")
        expect(instance.log_path("spec")).to include(env_path)
      end
    end
  end
end
