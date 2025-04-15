# spec/application_spec.rb
require "spec_helper"

RSpec.describe ElxApp::Application do
  let(:options) { ElxApp::Options.new }
  let(:app) { described_class.new(options: options) }

  describe "#parse" do
    it "parses help option" do
      expect { app.parse(["--help"]) }.to output(/Usage:/).to_stdout
    end

    it "sets verbose flag" do
      app.parse(["--verbose"])
      expect(options.verbose).to be true
      expect(app.logger.level).to eq Logger::DEBUG
    end

    it "sets quiet mode" do
      app.parse(["--quiet"])
      expect(options.verbose).to be false
      expect(app.logger.level).to eq Logger::ERROR
    end

    it "sets log file" do
      app.parse(["--log", "output.log"])
      expect(options.log_file).to eq "output.log"
    end
  end

  describe "#run" do
    it "raises NotImplementedError" do
      expect { app.run }.to raise_error(NotImplementedError)
    end
  end
end
