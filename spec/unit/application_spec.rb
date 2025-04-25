# frozen_string_literal: true

require "spec_helper"

RSpec.describe ElxApp::Application do
  let(:options) { ElxApp::Options.new(app: "app_spec") }
  let(:app) { described_class.new(options: options) }
  let(:ls_app) { described_class.new(options: options) }

  describe "#parse" do
    # it "parses help option" do
    #   expect { app.parse(["--help"]) }.to output(/Usage:/).to_stdout
    # end

    it "sets output_level based on verbose flag" do
      app.parse(["--verbose"])
      expect(options.output_level).to be "verbose"
    end

    it "sets output_level based on quiet flag" do
      app.parse(["--quiet"])
      expect(options.output_level).to be "quiet"
    end

    it "sets log file" do
      app.parse(["--log-file", "output.log"])
      expect(options.log_file).to eq "output.log"
    end

    it "set log to default log_file with --log but no --log_file arg" do
      app.parse(["--log"])
      expect(options.log_file).to include("app_spec.log")
    end

    it "set log to true when given arg" do
      app.parse(["--log", "output.log"])
      expect(options.log).to be true
    end

    it "set log to true whithout arg" do
      app.parse(["--log"])
      expect(options.log).to be true
    end
  end

  describe "using listeners" do
    it "allow app to hook on event" do
      ls_app.on_parse do |_parser, _options, args|
        args << "New arg"
      end
      ls_app.parse %w[-v ArgOne]
      expect(ls_app.args).to include(/New arg/)
    end
  end

  describe "#run" do
    it "raises NotImplementedError" do
      expect { app.run }.to raise_error(NotImplementedError)
    end
  end
end
