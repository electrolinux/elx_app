# frozen_string_literal: true

require "spec_helper"

APP_CFG_PATH = "spec/support/application"
APP_CFG_MAIN = "main.yml"

def create_config
  cfg_file = File.join(APP_CFG_PATH, APP_CFG_MAIN)
  File.write(cfg_file, <<~YML)
    ---
    foo:
      bar: baz
  YML
end

RSpec.describe ElxApp::Application do
  let(:options) { ElxApp::Options.new(app: "app_spec") }
  let(:app) { described_class.new(options: options) }
  let(:ls_app) { described_class.new(options: options) }
  let(:cfg_path) { APP_CFG_PATH }

  before do
    FileUtils.mkdir_p(cfg_path)
    FileUtils.rm_rf("#{cfg_path}/*")
    create_config
  end

  after do
    FileUtils.rm_rf("#{cfg_path}/*")
  end

  describe "#parse" do
    it "sets output_level based on verbose flag" do
      app.parse(["--verbose"])
      expect(options.output_level).to be "verbose"
    end

    it "sets output_level based on quiet flag" do
      app.parse(["--quiet"])
      expect(options.output_level).to be "quiet"
    end

    it "sets log file" do
      log_file = File.join(ENV.fetch("LOG_PATH", "./log"), "output.log")
      app.parse(["--log-file", log_file])
      expect(options.log_file).to eq log_file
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

    it "sets config file" do
      app.parse(["--config-file", File.join(APP_CFG_PATH, APP_CFG_MAIN)])
      expect(options.config_file).to eq File.join(APP_CFG_PATH, APP_CFG_MAIN)
      expect(options.config).to be true
      expect(app.config.get("foo.bar")).to eq "baz"
    end

    it "set config to default config_file with --config but no --config-file arg" do
      # expect(options.config_file).to include("app_spec.yml")
      app.parse(["--config"])
      expect(options.config).to be true
      expect(app.config.get("configfile")).to include("app_spec.yml")
    end

    # it "raises ExitError for unwritable config file" do
    #   expect {
    #     app.parse(["--config-file", "/root/inaccessible.yml"])
    #   }.to raise_error(ElxApp::ExitError)
    # end
  end

  describe "#initialize" do
    it "initializes config from file when --config-file is provided" do
      app.parse(["--config-file", File.join(APP_CFG_PATH, APP_CFG_MAIN)])
      expect(app.config.get("foo.bar")).to eq "baz"
    end

    it "initializes default config when no config file is provided" do
      app = described_class.new(options: options)
      expect(app.config).to be_a(ElxApp::Config)
      expect(app.config.get("missing")).to be_nil
    end
  end

  describe "using listeners" do
    it "allow app to hook on event" do
      ls_app.on_parse do |_parser, _options, args|
        args << "New arg"
      end
      ls_app.parse %w[-v ArgOne]
      expect(ls_app.args).to include("New arg")
    end
  end

  describe "#run" do
    it "raises NotImplementedError" do
      expect { app.run }.to raise_error(NotImplementedError)
    end
  end
end
