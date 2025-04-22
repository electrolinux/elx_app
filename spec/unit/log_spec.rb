# frozen_string_literal: true

require "logger"
require "fileutils"

require "elx_app/log"

module ElxApp
  # testing Log
  RSpec.describe Log do
    # rubocop:disable RSpec/VerifiedDoubles
    let(:logger) { spy("logger") }
    # rubocop:enable RSpec/VerifiedDoubles
    let(:demo) { QuickLog.new(logger: logger) }

    describe "::with_logging -" do
      it "logs before running a block" do
        msg = "Log::with_logging, Test one"
        demo.with_logging(msg) { "Test one" }
        expect(logger).to have_received(:info).with(/Test one/)
      end

      it "returns value" do
        msg = "Log::with_logging, Test two"
        value = demo.with_logging(msg) { "Test two" }
        expect(value).to eq "Test two"
      end

      it "allows specifying logging level" do
        msg = "Log::with_logging, Test three"
        demo.with_logging(msg, level: :debug) { "Test three" }
        expect(logger).to have_received(:debug).with(">>> Run '#{msg}'")
      end

      # it "logs return value when requested" do
      #   msg = "Log::with_logging, Test four"
      #   value = demo.with_logging(msg, "debug", log_return: true) do
      #     "Test four"
      #   end
      #   expect(File.read(logfile)).to include("DEBUG -- : <<< Return #{value}")
      # end

      # it "logs and re-raises a SystemCallError" do
      #   msg = "Making a system call error"
      #   expect { demo.with_logging(msg) { File.read("not-a-file") } }.to raise_error(SystemCallError)
      #   expect(File.read(logfile)).to include("ERROR -- : !!! SysCallError '#{msg}' -")
      # end

      # it "logs and re-raise a StandardError" do
      #   msg = "Making a standard error"
      #   expect { demo.with_logging(msg) { raise "Something went wrong" } }.to raise_error(StandardError)
      #   expect(File.read(logfile)).to include("ERROR -- : !!! Failed '#{msg}' -")
      # end

      # it "raises when no block is given" do
      #   expect { demo.with_logging("without a block..") }.to raise_error(StandardError, /No block given/)
      # end

      # context "when no logger is defined" do
      #   it "raises 'No logger given'" do
      #     nologger = NoLogger.new
      #     expect { nologger.with_logging("testing") { "bad" } }.to raise_error(StandardError, /No logger given/)
      #   end
      # end

      # context "when logger is not initialized" do
      #   it "raises 'Logger not initialized'" do
      #     nolog = QuickLog.new(nil)
      #     expect { nolog.with_logging("testing") { "bad" } }.to raise_error(StandardError, /No logger given/)
      #   end
      # end
    end
  end
end
