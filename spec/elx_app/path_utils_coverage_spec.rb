# frozen_string_literal: true

require "tmpdir"
require "spec_helper"
require "elx_app/path_utils"

RSpec.describe ElxApp::PathUtils do
  let(:demo) do
    Class.new do
      include ElxApp::PathUtils
    end
  end
  let(:instance) { demo.new }
  let(:tmpdir) { Dir.mktmpdir }

  after do
    FileUtils.rm_rf(tmpdir)
  end

  describe "#path_readable?" do
    context "when path expansion fails" do
      it "raises Error for invalid path format" do
        # Mock File.expand_path to raise ArgumentError after validation passes
        valid_path = "/some/valid/path"
        allow(File).to receive(:expand_path).and_call_original
        allow(File).to receive(:expand_path).with(valid_path).and_raise(ArgumentError, "Invalid encoding")
        expect { instance.path_readable?(valid_path) }.to raise_error(ElxApp::Error, /Invalid path format/)
      end
    end

    context "when path exists but is not readable" do
      it "returns false for non-readable directory" do
        # This tests the case where Dir.exist? is true but File.readable? is false
        allow(Dir).to receive(:exist?).and_return(true)
        allow(File).to receive(:readable?).and_return(false)
        expect(instance.path_readable?(tmpdir)).to be false
      end
    end
  end

  describe "#path_writable?" do
    context "when path expansion fails" do
      it "raises Error for invalid path format" do
        # Mock File.expand_path to raise ArgumentError
        valid_path = "/some/valid/path"
        allow(File).to receive(:expand_path).and_call_original
        allow(File).to receive(:expand_path).with(valid_path).and_raise(ArgumentError, "Invalid byte sequence")
        expect { instance.path_writable?(valid_path) }.to raise_error(ElxApp::Error, /Invalid path format/)
      end
    end

    context "when infinite recursion is detected" do
      it "detects infinite recursion with circular symlinks" do
        # Use a more targeted approach - allow other calls but stub our specific path
        test_path = "/some/circular/path"
        allow(File).to receive(:expand_path).and_call_original
        allow(File).to receive(:expand_path).with(test_path).and_return(test_path)
        allow(Dir).to receive(:exist?).and_call_original
        allow(Dir).to receive(:exist?).with(test_path).and_return(false)

        # Create a visited set with the path already in it to simulate infinite recursion
        visited = Set.new([test_path])

        expect do
          instance.path_writable?(test_path, visited)
        end.to raise_error(ElxApp::Error, /Infinite recursion detected/)
      end

      it "raises ElxApp::Error when path is already in visited set" do
        visited = Set.new
        test_path = "/some/test/path"
        visited.add(test_path)

        expect do
          instance.path_writable?(test_path, visited)
        end.to raise_error(ElxApp::Error, /Infinite recursion detected/)
      end
    end

    context "when recursion depth exceeds limit" do
      it "raises error when recursion depth exceeds limit" do
        # Create a deep directory structure that would exceed the limit
        tmpdir = Dir.mktmpdir
        begin
          deep_path = tmpdir
          # Create a path deeper than MAX_RECURSION_DEPTH (100)
          105.times do |i|
            deep_path = File.join(deep_path, "level#{i}")
          end

          expect { instance.path_writable?(deep_path) }.to raise_error(ElxApp::Error, /Recursion depth limit exceeded/)
        ensure
          FileUtils.rm_rf(tmpdir)
        end
      end
    end

    context "when checking parent directory recursively" do
      it "checks parent directory when current path doesn't exist" do
        tmpdir = Dir.mktmpdir
        begin
          # Create a non-existent subdirectory path
          non_existent_path = File.join(tmpdir, "subdir", "another_subdir")

          # This should trigger the recursive call to check parent directory
          result = instance.path_writable?(non_existent_path)
          expect(result).to be true
        ensure
          FileUtils.rm_rf(tmpdir)
        end
      end
    end

    context "when checking filesystem roots" do
      it "returns false for Unix root" do
        expect(instance.path_writable?("/")).to be false
      end

      it "returns false for Windows root" do
        allow(File).to receive(:expand_path).and_call_original
        allow(File).to receive(:expand_path).with("C:\\").and_return("C:\\")

        expect(instance.path_writable?("C:\\")).to be false
      end
    end
  end

  describe "#ensure_writable_file" do
    context "when path expansion fails" do
      it "raises Error for invalid file path format" do
        valid_file = "/some/valid/file.txt"
        allow(File).to receive(:expand_path).and_call_original
        allow(File).to receive(:expand_path).with(valid_file).and_raise(ArgumentError, "Invalid encoding")
        expect do
          instance.ensure_writable_file(valid_file)
        end.to raise_error(ElxApp::Error, /Invalid file path format/)
      end
    end

    context "when file doesn't exist and parent directory needs creation" do
      it "creates parent directories and checks writability" do
        tmpdir = Dir.mktmpdir
        begin
          # Create a file path with non-existent parent directories
          file_path = File.join(tmpdir, "new_dir", "subdir", "test.txt")

          # This should trigger FileUtils.mkdir_p and parent directory writable check
          result = instance.ensure_writable_file(file_path)
          expect(result).to eq(file_path)
          expect(File.directory?(File.dirname(file_path))).to be true
        ensure
          FileUtils.rm_rf(tmpdir)
        end
      end
    end

    context "when parent directory is not writable" do
      it "raises PathNotWritableError" do
        tmpdir = Dir.mktmpdir
        begin
          # Create a file path with non-existent parent directories
          file_path = File.join(tmpdir, "new_dir", "test.txt")
          parent_dir = File.dirname(file_path)

          # Mock FileUtils.mkdir_p to succeed but File.writable? to fail
          allow(FileUtils).to receive(:mkdir_p).with(parent_dir)
          allow(File).to receive(:writable?).with(parent_dir).and_return(false)
          allow(File).to receive(:exist?).with(file_path).and_return(false)
          allow(File).to receive(:writable?).with(file_path).and_return(false)

          expect do
            instance.ensure_writable_file(file_path)
          end.to raise_error(ElxApp::PathNotWritableError)
        ensure
          FileUtils.rm_rf(tmpdir)
        end
      end
    end
  end

  describe "#ensure_writable_path" do
    context "when path expansion fails" do
      it "raises Error for invalid path format" do
        valid_path = "/some/valid/path"
        allow(File).to receive(:expand_path).and_call_original
        allow(File).to receive(:expand_path).with(valid_path).and_raise(ArgumentError, "Bad path")
        expect do
          instance.ensure_writable_path(valid_path)
        end.to raise_error(ElxApp::Error, /Invalid path format/)
      end
    end

    context "when Errno::EACCES is raised" do
      it "raises PathNotWritableError" do
        tmpdir = Dir.mktmpdir
        begin
          test_path = File.join(tmpdir, "test_dir")

          # Mock File.writable? to raise Errno::EACCES
          allow(File).to receive(:exist?).with(test_path).and_return(true)
          allow(File).to receive(:directory?).with(test_path).and_return(true)
          allow(File).to receive(:writable?).with(test_path).and_raise(Errno::EACCES, "Permission denied")

          expect do
            instance.ensure_writable_path(test_path)
          end.to raise_error(ElxApp::PathNotWritableError)
        ensure
          FileUtils.rm_rf(tmpdir)
        end
      end
    end
  end

  describe "#ensure_readable_path" do
    context "when path expansion fails" do
      it "raises Error for invalid path format" do
        valid_path = "/some/valid/path"
        allow(File).to receive(:expand_path).and_call_original
        allow(File).to receive(:expand_path).with(valid_path).and_raise(ArgumentError, "Invalid path")
        expect do
          instance.ensure_readable_path(valid_path)
        end.to raise_error(ElxApp::Error, /Invalid path format/)
      end
    end

    context "when path doesn't exist and needs to be created" do
      it "creates the path and ensures it's readable" do
        tmpdir = Dir.mktmpdir
        begin
          test_path = File.join(tmpdir, "new_readable_dir")

          # This should trigger path creation and readability check
          result = instance.ensure_readable_path(test_path)
          expect(result).to eq(test_path)
          expect(File.directory?(test_path)).to be true
          expect(File.readable?(test_path)).to be true
        ensure
          FileUtils.rm_rf(tmpdir)
        end
      end
    end

    context "when path exists but is not readable" do
      it "raises PathNotReadableError" do
        path = File.join(tmpdir, "test_readable")
        FileUtils.mkdir_p(path)
        allow(File).to receive(:readable?).with(path).and_return(false)
        expect do
          instance.ensure_readable_path(path)
        end.to raise_error(ElxApp::PathNotReadableError)
      end
    end
  end

  describe "#is_filesystem_root?" do
    it "detects Unix filesystem root" do
      expect(instance.send(:is_filesystem_root?, "/")).to be true
      expect(instance.send(:is_filesystem_root?, "/home")).to be false
    end

    it "detects Windows filesystem roots" do
      expect(instance.send(:is_filesystem_root?, "C:\\")).to be true
      expect(instance.send(:is_filesystem_root?, "D:\\")).to be true
      expect(instance.send(:is_filesystem_root?, "C:\\some\\path")).to be false
    end
  end

  describe "#env_base_path?" do
    it "returns true when BASE_PATH is set and readable" do
      tmpdir = Dir.mktmpdir
      begin
        ENV["BASE_PATH"] = tmpdir
        expect(instance.send(:env_base_path?)).to be true
      ensure
        ENV.delete("BASE_PATH")
        FileUtils.rm_rf(tmpdir)
      end
    end

    it "returns false when BASE_PATH is not set" do
      ENV.delete("BASE_PATH")
      expect(instance.send(:env_base_path?)).to be false
    end
  end

  describe "#env_log_path?" do
    it "returns true when LOG_PATH is set and writable" do
      tmpdir = Dir.mktmpdir
      begin
        ENV["LOG_PATH"] = tmpdir
        expect(instance.send(:env_log_path?)).to be true
      ensure
        ENV.delete("LOG_PATH")
        FileUtils.rm_rf(tmpdir)
      end
    end

    it "returns false when LOG_PATH is not set" do
      ENV.delete("LOG_PATH")
      expect(instance.send(:env_log_path?)).to be false
    end
  end

  describe "#config_path" do
    it "returns BASE_PATH when env_base_path? is true" do
      tmpdir = Dir.mktmpdir
      begin
        ENV["BASE_PATH"] = tmpdir
        expect(instance.config_path("testapp")).to eq(tmpdir)
      ensure
        ENV.delete("BASE_PATH")
        FileUtils.rm_rf(tmpdir)
      end
    end

    it "returns /etc/app_name when running as root" do
      allow(Process).to receive(:uid).and_return(0)
      expect(instance.config_path("testapp")).to eq("/etc/testapp")
    end

    it "returns home config path when not root" do
      allow(Process).to receive(:uid).and_return(1000)
      allow(Dir).to receive(:home).and_return("/home/user")
      expect(instance.config_path("testapp")).to eq("/home/user/.config/testapp")
    end
  end

  describe "#log_path" do
    it "returns LOG_PATH when env_log_path? is true" do
      tmpdir = Dir.mktmpdir
      begin
        ENV["LOG_PATH"] = tmpdir
        expect(instance.log_path("testapp")).to eq(tmpdir)
      ensure
        ENV.delete("LOG_PATH")
        FileUtils.rm_rf(tmpdir)
      end
    end

    it "returns /var/log/app_name when running as root" do
      allow(Process).to receive(:uid).and_return(0)
      expect(instance.log_path("testapp")).to eq("/var/log/testapp")
    end

    it "returns home log path when not root" do
      allow(Process).to receive(:uid).and_return(1000)
      allow(Dir).to receive(:home).and_return("/home/user")
      expect(instance.log_path("testapp")).to eq("/home/user/log/testapp")
    end
  end

  describe "#validate_path_input" do
    context "with different contexts" do
      it "uses custom context in error messages" do
        expect do
          instance.send(:validate_path_input, nil, "custom context")
        end.to raise_error(ElxApp::Error, /Invalid custom context: custom context cannot be nil/)
      end

      it "handles non-string types" do
        expect do
          instance.send(:validate_path_input, 123, "numeric path")
        end.to raise_error(ElxApp::Error, /Invalid numeric path: numeric path must be a string/)
      end
    end
  end
end
