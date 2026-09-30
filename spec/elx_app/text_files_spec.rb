# frozen_string_literal: true

require "elx_app/text_files"
require "tmpdir"
require "fileutils"

module ElxApp
  RSpec.describe "ElxApp::TextFiles module" do
    let(:demo) { TfDemo.new }
    let(:source_dir) { Dir.mktmpdir("text-files") }
    let(:glob) { File.join(source_dir, "**/*") }

    before do
      File.write(File.join(source_dir, "sample.rb"), "puts 'hello'\n")
    end

    after do
      FileUtils.remove_entry(source_dir)
    end

    describe "#gather_files_from_patterns" do
      it "return an array of 'text' files from glob" do
        expect(demo.gather_files_from_patterns([glob])).to be_a(Array)
      end

      it "return an array of 'text' files from directory" do
        expect(demo.gather_files_from_patterns([source_dir])).to be_a(Array)
      end

      it "create a hash of languages by files" do
        demo.gather_files_from_patterns([glob])
        expect(demo.files_language).to be_a(Hash)
      end

      it "raise NoTextFilesError when no matches found" do
        expect { demo.gather_files_from_patterns(["./*.nope"]) }.to raise_error(NoTextFilesError)
      end
    end
  end

  RSpec.describe ElxApp::TextFiles::FromGit do
    let(:demo) do
      Class.new do
        include ElxApp::TextFiles
      end.new
    end
    let(:tmpdir) { Dir.mktmpdir }
    let(:git_path) { tmpdir }
    let(:logger) { Logger.new(StringIO.new) }

    before do
      Dir.chdir(git_path) do
        system("git init -q")
        File.write("text.txt", "hello")
        File.write("binary.bin", "\x00\x01\x02")
        system("git add .")
        env = {
          "GIT_AUTHOR_NAME" => "Test",
          "GIT_AUTHOR_EMAIL" => "test@example.com",
          "GIT_COMMITTER_NAME" => "Test",
          "GIT_COMMITTER_EMAIL" => "test@example.com"
        }
        system(env, "git commit -m 'init' -q")
      end
    end

    after do
      FileUtils.rm_rf(tmpdir)
    end

    describe "#select_files_from_git" do
      it "returns text files from git" do
        files = demo.select_files_from_git(git_path, logger: logger)
        expect(files).to include("text.txt")
        expect(files).not_to include("binary.bin")
      end

      it "raises NoTextFilesError when no text files" do
        empty_dir = Dir.mktmpdir
        Dir.chdir(empty_dir) { system("git init -q") }
        expect { demo.select_files_from_git(empty_dir, logger: logger) }.to raise_error(ElxApp::NoTextFilesError)
        FileUtils.rm_rf(empty_dir)
      end

      it "works without logger" do
        files = demo.select_files_from_git(git_path, logger: nil)
        expect(files).to include("text.txt")
        expect(files).not_to include("binary.bin")
      end

      it "broadcasts selected_files event" do
        received = nil
        demo.on(:selected_files) { |event| received = event }
        files = demo.select_files_from_git(git_path, logger: logger)
        expect(received).not_to be_nil
        expect(received[:files]).to eq(files)
        expect(received[:path]).to eq(git_path)
      end
    end

    describe "#list_and_filter_files" do
      it "lists and filters files" do
        logger = Logger.new(StringIO.new)
        files = demo.list_and_filter_files(git_path, cmd: "git ls-files", logger: logger)
        expect(files).to include("text.txt")
      end
    end

    describe "#select_text_files" do
      it "selects only text files" do
        git_files = ["text.txt", "binary.bin"]
        io = StringIO.new
        logger = Logger.new(io)
        selected = demo.select_text_files(git_path, git_files, logger: logger)
        expect(selected).to eq(["text.txt"])
        expect(io.string).to match(/Skipping 'binary.bin'/)
      end
    end
  end
end
