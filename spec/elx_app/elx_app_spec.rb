# frozen_string_literal: true

RSpec.describe ElxApp do
  it "has a version number" do
    expect(ElxApp::VERSION).not_to be_nil
  end

  describe ".app_quit" do
    it "raises SystemExit with status code and message" do
      ENV["APP_ENV"] = "demo"
      expect { described_class.app_quit(status_code: 2, message: "Test exit") }
        .to raise_error(SystemExit)
      ENV["APP_ENV"] = "test"
    rescue SystemExit
      # do nothing
    end

    it "output message to stderr" do
      ENV["APP_ENV"] = "demo"
      expect { described_class.app_quit(status_code: 2, message: "Test exit") }
        .to output(/Test exit/).to_stderr
      ENV["APP_ENV"] = "test"
    rescue SystemExit
      # do nothing
    end

    it "does not raise ExitError in test environment" do
      ENV["APP_ENV"] = "test"
      expect { described_class.app_quit(status_code: 1, message: "Test") }.not_to raise_error
      ENV["APP_ENV"] = nil
    end

    # it "does not raise ExitError in console mode" do
    #   allow($PROGRAM_NAME).to receive(:to_s).and_return("console")
    #   expect { described_class.app_quit(status_code: 1, message: "Test") }.not_to raise_error
    # end
  end

  describe ".skip_exit" do
    it "returns true in test environment" do
      ENV["APP_ENV"] = "test"
      expect(described_class.skip_exit).to be true
      ENV["APP_ENV"] = nil
    end

    # it "returns true in console mode" do
    #   allow($PROGRAM_NAME).to receive(:to_s).and_return("console")
    #   expect(described_class.skip_exit).to be true
    # end

    it "returns false otherwise" do
      ENV["APP_ENV"] = "demo"
      expect(described_class.skip_exit).to be false
    end
  end

  describe ElxApp::PathError do
    it "accept a path argument" do
      raise described_class, "/somepath"
    rescue described_class => e
      expect(e.path).to eq "/somepath"
    end

    it "build a default message" do
      raise described_class, "/somepath"
    rescue described_class => e
      expect(e.message).to eq "Problem with path '/somepath'"
    end
  end

  describe ElxApp::FileNotWritableError do
    it "build a default message" do
      raise described_class, "/somefile"
    rescue ElxApp::PathError => e
      expect(e.message).to eq "File '/somefile' is not writable"
    end
  end

  describe ElxApp::PathDoesNotExistError do
    it "build a default message" do
      raise described_class, "/somepath"
    rescue ElxApp::PathError => e
      expect(e.message).to eq "Path '/somepath' does not exist"
    end
  end
end
