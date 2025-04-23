# frozen_string_literal: true

require "spec_helper"
require "optparse"

RSpec.describe ElxApp::Options do
  let(:options) { described_class.new(app: "test", version: "1.0.0") }

  describe "#define_options" do
    it "sets up help option" do
      parser = OptionParser.new
      options.define_options(parser)
      expect { parser.parse!(["--help"]) }.to output(/Usage: test/).to_stdout
    end

    it "sets up verbose option" do
      parser = OptionParser.new
      options.define_options(parser)
      parser.parse!(["--verbose"])
      expect(options.output_level).to be "verbose"
    end

    it "sets up quiet option" do
      parser = OptionParser.new
      options.define_options(parser)
      parser.parse!(["--quiet"])
      expect(options.output_level).to be "quiet"
    end

    it "sets up log file option" do
      parser = OptionParser.new
      options.define_options(parser)
      parser.parse!(["--log", "output.log"])
      expect(options.log_file).to eq "output.log"
    end

    it "raise if both verbose and quiet options are given" do
      parser = OptionParser.new
      options.define_options(parser)
      expect do
        parser.parse!(["-v", "-q"])
      end.to raise_error(OptionParser::InvalidOption, /Cannot combine --verbose and --quiet/)
    end
  end
end
