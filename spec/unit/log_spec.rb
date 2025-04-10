# frozen_string_literal: true

require "logger"
require "fileutils"

require "elx_app/log"

module ElxApp
  class NoLogger
    include LogBlock
    attr_reader :logger
  end

  RSpec.describe LogBlock do
    let(:log_path) { ENV["LOG_PATH"] || File.join("spec", "support", "log") }
    let(:logfile)  { File.join(log_path, "log_spec.log") }
    let(:logger)   { Logger.new(logfile) }
    let(:demo)     { QuickLog.new(logfile) }

    before do
      FileUtils.mkdir_p(log_path)
      File.unlink(logfile) if File.exist?(logfile)
    end

    describe "::with_logging" do
      it "logs before running a block and returns value" do
        msg = "LogBlock::with_logging, Test one"
        value = demo.with_logging(msg) do
          "Test one"
        end
        expect(value).to eq "Test one"
        expect(File.read(logfile)).to include(msg)
      end

      it "allows specifying logging method" do
        msg = "LogBlock::with_logging, Test two"
        value = demo.with_logging(msg, "info") do
          "Test two"
        end
        expect(value).to eq "Test two"
        expect(File.read(logfile)).to include("INFO -- : >>> Run '#{msg}'")
      end

      it "logs return value when requested" do
        msg = "LogBlock::with_logging, Test three"
        value = demo.with_logging(msg, "debug", log_return: true) do
          "Test three"
        end
        expect(value).to eq "Test three"
        expect(File.read(logfile)).to include("DEBUG -- : >>> Run '#{msg}'")
        expect(File.read(logfile)).to include("DEBUG -- : <<< Return #{value}")
      end

      it "logs a SystemCallError and re-raises" do
        msg = "Making a system call error"
        expect { demo.with_logging(msg) { File.read("not-a-file") } }.to raise_error(SystemCallError)
        expect(File.read(logfile)).to include("ERROR -- : !!! SysCallError '#{msg}' -")
      end

      it "logs a StandardError and re-raises" do
        msg = "Making a standard error"
        expect { demo.with_logging(msg) { raise "Something went wrong" } }.to raise_error(StandardError)
        expect(File.read(logfile)).to include("ERROR -- : !!! Failed '#{msg}' -")
      end

      it "raises when no block is given" do
        expect { demo.with_logging("without a block..") }.to raise_error(StandardError, /No block given/)
      end

      context "when no logger is defined" do
        it "raises 'No logger given'" do
          nologger = NoLogger.new
          expect { nologger.with_logging("testing") { "bad" } }.to raise_error(StandardError, /No logger given/)
        end
      end

      context "when logger is not initialized" do
        it "raises 'Logger not initialized'" do
          nolog = QuickLog.new(nil)
          expect { nolog.with_logging("testing") { "bad" } }.to raise_error(StandardError, /No logger given/)
        end
      end
    end

    describe QuickLog do
      it "allows quick use of the with_logging method" do
        expect(demo).to be_a(QuickLog)
      end
    end
  end
end
