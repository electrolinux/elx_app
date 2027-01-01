# frozen_string_literal: true

require "tmpdir"
require "fileutils"

require "spec_helper"
require "elx_app/application"
require "elx_app/options"
require "stringio"

def create_config(path)
  cfg_file = File.join(path, "demo.yml")
  File.write(cfg_file, <<~YML)
    ---
    path: #{path}
    configfile: #{cfg_file}
    foo:
      bar: baz
      baz: qux
  YML
end

class TestGenericOptions < ElxApp::Options
  protected

  def selected_generics
    %i[output_level log config]
  end
end

class TestApp < ElxApp::Application
  def use_generics
    %i[output_level log config]
  end

  def default_options
    TestGenericOptions.new
  end
end

# Fake App for testing some parse path
class ParsedApp < TestApp
  def parsed(*args)
    raise ElxApp::Error, "Error in parsed"
  end
end

class StartedApp < TestApp
  def run
    $stdout.puts "StartedApp run"
  end
end

class SpyConfigApp < TestApp
  def run
    $stdout.puts "SpyConfigApp run"
  end

  def show_cached_config
    cached_config
  end
end

# Tests for ElxApp::Application
#
RSpec.describe ElxApp::Application do
  let(:tmpdir) { Dir.mktmpdir }
  let(:options) { TestGenericOptions.new(app: "test_app", usage: "Test app", version: "1.0.0") }
  let(:app) { TestApp.new(options: options) }

  before do
    create_config(tmpdir)
  end

  after do
    FileUtils.rm_rf(tmpdir)
  end

  describe "#initialize" do
    it "raises ArgumentError for invalid options" do
      expect { described_class.new(options: "invalid") }
        .to raise_error(ArgumentError, /options must be an ElxApp::Options instance/)
    end

    it "initializes with default config and args" do
      expect(app.config).to be_a(ElxApp::Config)
      expect(app.args).to eq([])
    end

    it "does not start the application while constructing it" do
      expect_any_instance_of(described_class).not_to receive(:start)
      TestApp.new(options: options)
    end
  end

  describe "#options_class" do
    it "uses Options class by default" do
      app = described_class.new
      expect(app.options).to be_a(ElxApp::Options)
    end
  end

  describe "#parse" do
    it "parses arguments and stores them in args" do
      app.parse(["--verbose", "arg1", "arg2"])
      expect(app.args).to eq(%w[arg1 arg2])
    end

    it "broadcasts parsed event with block subscriber" do
      called = false
      allow(app).to receive(:run)
      app.on(:parsed) do |*args|
        _, _, args = args
        called = args
      end
      app.start(["arg1"])
      expect(called).to eq(["arg1"])
    end

    it "broadcasts parsed event with method subscriber" do
      custom_app = Class.new(TestApp) do
        def run; end

        def parsed(*args)
          _, _, args = args
          @called = args
        end
      end.new(options: options)

      custom_app.start(["arg1"])
      expect(custom_app.instance_variable_get(:@called)).to eq(["arg1"])
    end

    # TODO: fix
    it "calls multiple parsed subscribers" do
      custom_app = Class.new(TestApp) do
        def run; end

        def parsed(*args)
          _, _, args = args
          @custom_called = args
        end
      end.new(options: options)

      custom_app.on(:parsed) do |*args|
        _, _, args = args
        custom_app.instance_variable_set(:@block_called, args)
      end
      custom_app.start(["arg1"])
      expect(custom_app.instance_variable_get(:@custom_called)).to eq(["arg1"])
      expect(custom_app.instance_variable_get(:@block_called)).to eq(["arg1"])
    end

    it "exit with error message for invalid config file" do
      options = TestGenericOptions.new(app: "test_app", usage: "Test app", version: "1.0.0")
      app = TestApp.new(options: options)

      argv = %w[--config-file /invalid.yml]
      expect { app.parse(argv) }.to raise_error(ElxApp::ExitError) { |error| expect(error.status_code).to eq(1) }
        .and output(/Invalid config_file:/).to_stdout
    end

    it "exits cleanly with help message for -h" do
      expect { app.parse(["-h"]) }.to raise_error(ElxApp::ExitError) { |error| expect(error.status_code).to eq(0) }
        .and output(/Test app/).to_stdout
    end

    it "exits cleanly with help message for -h with parsed subscribers" do
      custom_app = Class.new(TestApp) do
        def parsed(*args)
          _, _, args = args
          @custom_called = args
        end
      end.new(options: options)

      custom_app.on(:parsed) do |*args|
        _, _, args = args
        custom_app.instance_variable_set(:@block_called, args)
      end
      expect { custom_app.start(["-h"]) }.to raise_error(ElxApp::ExitError)
        .and output(/Test app/).to_stdout
      expect(custom_app.instance_variable_get(:@custom_called)).to be_nil
      expect(custom_app.instance_variable_get(:@block_called)).to be_nil
    end

    it "lets subscriber errors propagate without presenting them as parser errors" do
      ppApp = ParsedApp.new
      expect { ppApp.start([]) }.to raise_error(ElxApp::Error, "Error in parsed")
        .and output("").to_stdout
    end
  end

  describe "#validate" do
    it "configures logger if log is enabled" do
      options = TestGenericOptions.new(app: "test_app", usage: "Test app", version: "1.0.0")
      options.instance_variable_set(:@log, true)
      options.instance_variable_set(:@log_file, File.join(tmpdir, "test.log"))
      options.instance_variable_set(:@log_level, Logger::INFO)
      app = TestApp.new(options: options)

      app.parse([])
      app.validate
      expect(app.logger).to be_a(Logger)
      expect(File.exist?(File.join(tmpdir, "test.log"))).to be true
    end
  end

  describe "#run" do
    it "raises NotImplementedError" do
      expect { app.run }.to raise_error(NotImplementedError, /Subclasses must implement `run`/)
    end
  end

  describe "#configure_logger" do
    it "raises PathNotWritableError for unwritable log file path" do
      options.instance_variable_set(:@log, true)
      options.instance_variable_set(:@log_file, "/root/test.log")
      expect { app.send(:configure_logger) }
        .to raise_error(ElxApp::PathNotWritableError, /root/)
    end
  end

  describe "#initialize_config" do
    it "raises Error for unreadable config file" do
      options.instance_variable_set(:@config, true)
      options.instance_variable_set(:@config_file, "/root/test.yml")
      expect { app.send(:initialize_config) }
        .to raise_error(ElxApp::Error, /root/)
    end
  end

  describe ".ensure_app" do
    [0, 1].each do |status|
      it "preserves explicit exit status #{status}" do
        exiting_app = Class.new(described_class)
        error = ElxApp::ExitError.new(status_code: status)
        allow(exiting_app).to receive(:new).and_raise(error)

        expect { described_class.ensure_app(exiting_app) }.to(raise_error { |raised| expect(raised).to equal(error) })
      end
    end

    context "when an ElxApp::Error is raised" do
      it "prints error message and quits" do
        failing_app = Class.new(described_class)
        allow(failing_app).to receive(:new).and_raise(ElxApp::Error, "Test error")

        expect { described_class.ensure_app(failing_app) }
          .to raise_error(ElxApp::ExitError) { |error| expect(error.status_code).to eq(1) }
      end
    end
  end

  describe "#prompt" do
    it "return a ElxApp::Prompt instance" do
      expect(app.prompt).to be_a(ElxApp::Prompt)
    end
  end

  describe "#app_quit" do
    it "raises an ExitError for the executable boundary" do
      expect { app.app_quit(status_code: 0, message: "Bye") }
        .to raise_error(ElxApp::ExitError, "Bye") { |error| expect(error.status_code).to eq(0) }
    end
  end

  describe "#start" do
    it "call parse, validate and run" do
      started = StartedApp.new
      expect { started.start([]) }.to output(/StartedApp run/).to_stdout
    end
  end

  describe "#cached_config" do
    it "return existing config" do
      spyConfig = SpyConfigApp.new
      spyConfig.start([])
      expect(spyConfig.show_cached_config).to eq(spyConfig.config)
    end
  end

  describe "#load_and_log_config" do
    it "load given config file" do
      filename = File.join(tmpdir, "demo.yml")
      app = SpyConfigApp.new
      app.start(["--config-file", filename])
      expect(app.config.get("configfile")).to eq filename
    end
  end
end
