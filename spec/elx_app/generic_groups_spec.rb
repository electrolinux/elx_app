# frozen_string_literal: true

require "spec_helper"
require "tmpdir"

RSpec.describe ElxApp::Application, "#use_generics" do
  def options_for(groups)
    Class.new(ElxApp::Options) do
      define_method(:selected_generics) { groups }
      protected :selected_generics
    end.new(app: "contract_test")
  end

  def application_for(groups, &behavior)
    Class.new(ElxApp::Application) do
      define_method(:use_generics) { groups }
      define_method(:run, behavior || proc {})
    end
  end

  it "defaults to no generic groups while retaining help and version" do
    app = described_class.new
    parser = OptionParser.new
    app.options.define_options(parser)

    expect(app.use_generics).to eq([])
    expect(app.options.generic_groups).to eq([])
    expect(parser.to_s).to include("--help", "--version")
    expect(parser.to_s).not_to include("--verbose", "--quiet", "--log", "--config")
  end

  it "accepts options selecting a subset of the application's capabilities" do
    app = application_for(%i[output_level log]).new(options: options_for([:output_level]))

    expect(app.options.generic_groups).to eq([:output_level])
  end

  it "rejects unused groups before configuration construction or execution" do
    options = options_for(%i[output_level config])
    app_class = application_for([])
    expect(ElxApp::Config).not_to receive(:new)
    expect(options).not_to receive(:define_options)

    expect { app_class.new(options: options) }
      .to raise_error(ArgumentError, /selects generic groups unused by .*output_level.*config/)
  end

  [nil, :log, "log", ["log"], [:unknown], [:log, nil]].each do |invalid|
    it "rejects invalid Options declarations: #{invalid.inspect}" do
      expect { application_for([]).new(options: options_for(invalid)) }
        .to raise_error(ArgumentError, /selected_generics must return an Array of symbols/)
    end

    it "rejects invalid Application declarations: #{invalid.inspect}" do
      expect { application_for(invalid).new }
        .to raise_error(ArgumentError, /use_generics must return an Array of symbols/)
    end
  end

  it "uses one output_level attribute to adapt normal output" do
    app_class = application_for([:output_level]) do
      display = ElxApp::Display.new(level: output_level)
      display.info("Result")
      display.verbose("Details")
    end

    { [] => "Result\n", ["--verbose"] => "Result\nDetails\n", ["--quiet"] => "" }.each do |argv, output|
      app = app_class.new(options: options_for([:output_level]))
      expect { app.start(argv) }.to output(output).to_stdout
    end
  end

  [%w[--verbose --quiet], %w[--quiet --verbose]].each do |argv|
    it "rejects conflicting output flags in order #{argv.join(" ")}" do
      app = application_for([:output_level]).new(options: options_for([:output_level]))
      expect { app.start(argv) }.to raise_error(ElxApp::ExitError)
        .and output(/Cannot combine --verbose and --quiet/).to_stdout
    end
  end

  it "writes application messages using the selected logger and level" do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "app.log")
      app_class = application_for([:log]) do
        logger.debug("Diagnostic")
        logger.info("Completed")
      end
      app = app_class.new(options: options_for([:log]))
      app.start(["--log-file", path, "--log-level", "INFO"])
      app.logger.close

      expect(File.read(path)).to include("Completed")
      expect(File.read(path)).not_to include("Diagnostic")
    ensure
      app&.logger&.close
    end
  end

  it "uses the loaded configuration in the application's result" do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "app.yml")
      File.write(path, "message: Configured result\n")
      app_class = application_for([:config]) { $stdout.puts config.get("message", "Default result") }

      expect { app_class.new(options: options_for([:config])).start([]) }
        .to output("Default result\n").to_stdout
      expect { app_class.new(options: options_for([:config])).start(["--config-file", path]) }
        .to output("Configured result\n").to_stdout
    end
  end
end
