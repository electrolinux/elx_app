# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "elx_app"
require_relative "../../exe/gem_to_markdown"

RSpec.describe ElxApp::ShareGemApp do
  let(:tmpdir) { Dir.mktmpdir }
  let(:options) { ElxApp::AppOptions.new(usage: "Test gem_to_markdown") }
  let(:app) { described_class.new(options: options, auto_start: false) }
  let(:version) { ElxApp::VERSION }

  before do
    allow(Dir).to receive(:pwd).and_return(tmpdir)
    File.write(File.join(tmpdir, "test.rb"), "# Test file")
  end

  after do
    FileUtils.rm_rf(tmpdir)
  end

  describe "#run" do
    it "generates gem markdown by default" do
      app.args = []
      app.run
      expect(File.exist?(File.join(tmpdir, "elx_app-#{version}.gem.md"))).to be true
    end

    it "generates lib markdown for 'lib' argument" do
      app.args = ["lib"]
      app.run
      expect(File.exist?(File.join(tmpdir, "elx_app-#{version}.lib.md"))).to be true
    end
  end

  describe "#files_to_markdown" do
    it "generates markdown for given files" do
      result = app.send(:files_to_markdown, ["test.rb"])
      expect(result).to include("`test.rb`:\n```ruby\n# Test file\n```\n---\n")
    end
  end

  describe ElxApp::AppOptions do
    describe "#help_footer" do
      it "displays help footer message" do
        expect { options.help_footer }.to output(/Argument can be 'spec', 'lib', 'exe' or 'gem'/).to_stdout
      end
    end
  end
end
