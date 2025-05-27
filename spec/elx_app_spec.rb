# frozen_string_literal: true

RSpec.describe ElxApp do
  it "has a version number" do
    expect(ElxApp::VERSION).not_to be_nil
  end

  describe ".app_quit" do
    it "raises ExitError with status code and message" do
      expect { ElxApp.app_quit(status_code: 2, message: "Test exit") }
        .to raise_error(ElxApp::ExitError)
      expect { ElxApp.app_quit(status_code: 2, message: "Test exit") }
        .to output(/Test exit/).to_stdout
    end

    it "does not raise ExitError in test environment" do
      ENV["APP_ENV"] = "test"
      expect { ElxApp.app_quit(status_code: 1, message: "Test") }.not_to raise_error
      ENV["APP_ENV"] = nil
    end

    it "does not raise ExitError in console mode" do
      allow($PROGRAM_NAME).to receive(:to_s).and_return("console")
      expect { ElxApp.app_quit(status_code: 1, message: "Test") }.not_to raise_error
    end
  end

  describe ".skip_exit" do
    it "returns true in test environment" do
      ENV["APP_ENV"] = "test"
      expect(ElxApp.skip_exit).to be true
      ENV["APP_ENV"] = nil
    end

    it "returns true in console mode" do
      allow($PROGRAM_NAME).to receive(:to_s).and_return("console")
      expect(ElxApp.skip_exit).to be true
    end

    it "returns false otherwise" do
      ENV["APP_ENV"] = nil
      allow($PROGRAM_NAME).to receive(:to_s).and_return("app.rb")
      expect(ElxApp.skip_exit).to be false
    end
  end
end
