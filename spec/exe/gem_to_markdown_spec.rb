# frozen_string_literal: true

require "fileutils"
require "spec_helper"
require "tmpdir"
require "elx_app"
load File.join(__dir__, "../../exe/gem_to_markdown")

RSpec.describe ElxApp::ShareGemApp do
  let(:tmpdir) { Dir.mktmpdir }
  let(:options) { ElxApp::AppOptions.new(usage: "Test gem_to_markdown") }
  let(:app) { described_class.new(options: options, auto_start: false) }
  let(:version) { ElxApp::VERSION }
  let(:gempath) { File.expand_path(".") }

  before do
    # allow(Dir).to receive(:pwd).and_return(tmpdir)
    File.write(File.join(tmpdir, "test.rb"), "# Test file")
  end

  after do
    FileUtils.rm_rf(tmpdir)
  end

  describe "app" do
    it "create app from loaded file" do
      out = app.inspect
      expect(out).to include("@config")
    end

    it "has the correct gempath" do
      # puts Rainbow(gempath).orangered
      expect(gempath).to include("elx_app")
    end
  end

  describe "#run" do
    it "generates gem markdown by default" do
      # app.args = ["-g", gempath]
      Dir.chdir(gempath) do
        filename = "elx_app-#{version}.gem.md"
        `rm #{filename}` if File.exist?(filename)
        app.run
        expect(File.exist?(File.join(gempath, "#{filename}"))).to be true
      end
    end

    it "generates lib markdown for 'lib' argument" do
      Dir.chdir(gempath) do
        filename = "elx_app-#{version}.lib.md"
        `rm #{filename}` if File.exist?(filename)
        app.args = %w[lib]
        app.run
        expect(File.exist?(File.join(gempath, "#{filename}"))).to be true
      end
    end
  end

  # describe "#files_to_markdown" do
  #   it "generates markdown for given files" do
  #     result = app.send(:files_to_markdown, ["test.rb"])
  #     expect(result).to include("`test.rb`:\n```ruby\n# Test file\n```\n---\n")
  #   end
  # end

  describe ElxApp::AppOptions do
    describe "#help_footer" do
      it "displays help footer message" do
        expect { options.help_footer }.to output(/Argument can be 'spec', 'lib', 'exe' or 'gem'/).to_stdout
      end
    end
  end
end
