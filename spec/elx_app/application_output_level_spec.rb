# frozen_string_literal: true

require "spec_helper"

RSpec.describe ElxApp::Application, "#output_level" do
  let(:verbosity) { ElxApp::Display::Verbosity }
  let(:options) do
    Class.new(ElxApp::Options) do
      protected

      def selected_generics
        [:output_level]
      end
    end.new
  end
  let(:application_class) do
    Class.new(described_class) do
      def use_generics
        [:output_level]
      end

      def run
        display = ElxApp::Display.new(level: output_level)
        display.info("Result")
        display.verbose("Details")
      end
    end
  end
  let(:app) { application_class.new(options: options) }

  it "defaults to INFO without selecting any generic group" do
    default_app = described_class.new

    expect(default_app.output_level).to eq(verbosity::INFO)
    expect(default_app).not_to respond_to(:output_level=)
  end

  { "info" => [], "verbose" => ["--verbose"], "quiet" => ["--quiet"] }.each do |name, flags|
    context "with #{name} output" do
      let(:level) { verbosity.const_get(name.upcase) }

      it "converts already parsed Options at construction while preserving their strings" do
        parser = OptionParser.new
        options.define_options(parser)
        parser.parse!(flags.dup)

        expect(app.output_level).to eq(level)
        expect(options.output_level).to eq(name)
      end

      it "refreshes the level after direct parsing and returns Options" do
        expect(app.output_level).to eq(verbosity::INFO)
        expect(app.parse(flags.dup)).to equal(options)
        expect(app.output_level).to eq(level)
      end

      it "provides the selected level to parsed listeners, validation and run" do
        observed = []
        app.on(:parsed) { |instance| observed << instance.output_level }
        allow(app).to receive(:validate) { observed << app.output_level }
        allow(app).to receive(:run) { observed << app.output_level }

        app.start(flags.dup)
        expect(observed).to eq([level, level, level])
      end
    end
  end

  it "refreshes the level on successive successful parses" do
    app.parse([])
    expect(app.output_level).to eq(verbosity::INFO)
    app.parse(["--verbose"])
    expect(app.output_level).to eq(verbosity::VERBOSE)
    app.parse([])
    expect(app.output_level).to eq(verbosity::VERBOSE)
  end

  [nil, "debug", "unknown", 2, :quiet].each do |invalid|
    it "rejects unknown Options output levels at construction: #{invalid.inspect}" do
      allow(options).to receive(:output_level).and_return(invalid)

      expect { app }.to raise_error(ArgumentError, /Invalid application output level:/)
    end
  end

  it "reports an invalid level produced during parsing as a parser error" do
    app
    allow(options).to receive(:output_level).and_return("unknown")

    expect { app.parse([]) }.to raise_error(ElxApp::ExitError) { |error| expect(error.status_code).to eq(1) }
      .and output(/Invalid application output level:/).to_stdout
    expect(app.output_level).to eq(verbosity::INFO)
  end

  { [] => "Result\n", ["--verbose"] => "Result\nDetails\n", ["--quiet"] => "" }.each do |flags, output|
    it "filters Display output with #{flags.inspect}" do
      expect { app.start(flags.dup) }.to output(output).to_stdout
    end
  end
end
