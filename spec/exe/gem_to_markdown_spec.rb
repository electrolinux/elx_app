# frozen_string_literal: true

require "fileutils"
require "spec_helper"
require "tmpdir"
require "elx_app"
load File.join(__dir__, "../../exe/gem_to_markdown")

RSpec.describe ElxApp::ShareGemApp do
  let(:tmpdir) { Dir.mktmpdir }
  let(:options) { ElxApp::AppOptions.new(usage: "Test gem_to_markdown") }
  let(:app) { described_class.new(options: options) }
  let(:version) { ElxApp::VERSION }
  let(:gempath) { File.join(tmpdir, "sample_gem") }
  let(:output_path) { File.join(tmpdir, "exports") }

  before do
    FileUtils.mkdir_p(File.join(gempath, "lib"))
    FileUtils.mkdir_p(File.join(gempath, "spec"))
    FileUtils.mkdir_p(File.join(gempath, "exe"))
    FileUtils.mkdir_p(output_path)
    File.write(File.join(gempath, "lib", "sample.rb"), "module Sample; end\n")
    File.write(File.join(gempath, "spec", "sample_spec.rb"), "RSpec.describe Sample; end\n")
    File.write(File.join(gempath, "exe", "sample"), "#!/usr/bin/env ruby\nputs :sample\n")
    File.write(File.join(gempath, "sample_gem.gemspec"), "Gem::Specification.new\n")
    File.write(File.join(gempath, "Gemfile"), "source 'https://rubygems.org'\n")
    File.write(File.join(gempath, "Rakefile"), "task :default\n")
    File.write(File.join(gempath, "README.md"), "# Sample gem\n")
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
      expect(gempath).to end_with("sample_gem")
    end
  end

  describe "#run" do
    it "creates one Markdown file per source while preserving the tree" do
      Dir.chdir(tmpdir) do
        app.start(%w[-g sample_gem -p exports lib])
      end

      exported = File.join(output_path, "lib", "sample.md")
      expect(File.read(exported)).to eq(<<~MARKDOWN)
        ### `lib/sample.rb`

        ```ruby
        module Sample; end
        ```
      MARKDOWN
    end

    it "supports multiple section arguments" do
      Dir.chdir(tmpdir) do
        app.start(%w[-g sample_gem -p exports spec exe])
      end

      expect(File).to exist(File.join(output_path, "spec", "sample_spec.md"))
      expect(File).to exist(File.join(output_path, "exe", "sample.md"))
      expect(File).not_to exist(File.join(output_path, "lib", "sample.md"))
    end

    it "uses --path as the exact destination directory" do
      destination = File.join(output_path, "custom")
      FileUtils.mkdir_p(destination)

      app.start(["-g", gempath, "-p", destination, "lib"])

      expect(File).to exist(File.join(destination, "lib", "sample.md"))
      expect(File).not_to exist(File.join(destination, "sample_gem"))
    end

    it "includes all code and copies existing Markdown for the gem selection" do
      app.start(["-g", gempath, "-p", output_path, "gem"])

      expect(File.read(File.join(output_path, "README.md"))).to eq("# Sample gem\n")
      expect(File).to exist(File.join(output_path, "sample_gem.md"))
      expect(File).to exist(File.join(output_path, "lib", "sample.md"))
      expect(File).to exist(File.join(output_path, "spec", "sample_spec.md"))
      expect(File).to exist(File.join(output_path, "exe", "sample.md"))
    end

    it "retains the historical aggregate output with --single-file" do
      app.start(["-s", "-g", gempath, "-p", output_path, "lib"])

      exported = File.join(output_path, "sample_gem-#{version}.lib.md")
      expect(File.read(exported)).to include("module Sample; end")
      expect(File).not_to exist(File.join(output_path, "lib", "sample.md"))
    end

    it "uses the gem selection when no argument is supplied" do
      app.start(["-g", gempath, "-p", output_path])

      expect(File).to exist(File.join(output_path, "README.md"))
    end

    it "ignores unknown selections when valid sections are also present" do
      app.start(["-g", gempath, "-p", output_path, "unknown", "lib"])

      expect(File).to exist(File.join(output_path, "lib", "sample.md"))
      expect(File).not_to exist(File.join(output_path, "spec", "sample_spec.md"))
    end

    it "creates an empty destination for only unknown selections" do
      app.start(["-g", gempath, "-p", output_path, "unknown"])

      expect(File).to exist(output_path)
      expect(Dir.children(output_path)).to be_empty
    end

    it "keeps Markdown files unchanged instead of wrapping them" do
      app.start(["-g", gempath, "-p", output_path, "gem"])

      copied = File.join(output_path, "README.md")
      expect(File.read(copied)).to eq(File.read(File.join(gempath, "README.md")))
    end

    it "uses the source filename as the Markdown heading" do
      app.start(["-g", gempath, "-p", output_path, "exe"])

      exported = File.join(output_path, "exe", "sample.md")
      expect(File.read(exported)).to start_with("### `exe/sample`\n\n```ruby\n")
    end

    it "resolves relative source and output paths from the invocation directory" do
      Dir.chdir(tmpdir) do
        app.start(%w[-g sample_gem -p exports lib])
      end

      expect(app.gem_path).to eq(gempath)
      expect(app.output_path).to eq(output_path)
    end

    it "writes to a md directory in the gem when --path is omitted" do
      app.start(["-g", gempath, "exe"])

      destination = File.join(gempath, "md")
      expect(app.destination_path).to eq(destination)
      expect(File).to exist(File.join(destination, "exe", "sample.md"))
    end

    it "excludes source files ignored by the gem repository" do
      File.write(File.join(gempath, ".gitignore"), "lib/ignored.rb\n")
      File.write(File.join(gempath, "lib", "ignored.rb"), "raise 'do not export'\n")
      system("git", "init", "--quiet", gempath, exception: true)

      app.start(["-g", gempath, "-p", output_path, "lib"])

      expect(File).to exist(File.join(output_path, "lib", "sample.md"))
      expect(File).not_to exist(File.join(output_path, "lib", "ignored.md"))

      single_file_app = described_class.new(options: ElxApp::AppOptions.new)
      single_file_app.start(["-s", "-g", gempath, "-p", output_path, "lib"])
      aggregate = File.read(File.join(output_path, "sample_gem-#{version}.lib.md"))
      expect(aggregate).not_to include("do not export")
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
        expect { options.help_footer }.to output(/Arguments can be 'spec', 'lib', 'exe' or 'gem'/).to_stdout
      end
    end
  end
end
