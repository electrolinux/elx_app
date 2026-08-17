# frozen_string_literal: true

RSpec.describe ElxApp do
  it "has a version number" do
    expect(ElxApp::VERSION).not_to be_nil
  end

  describe ".app_quit" do
    it "raises ExitError with status code and message" do
      expect { described_class.app_quit(status_code: 2, message: "Test exit") }
        .to raise_error(ElxApp::ExitError, "Test exit") do |error|
          expect(error.status_code).to eq(2)
        end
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
