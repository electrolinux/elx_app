# spec/options_spec.rb
require "spec_helper"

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
      expect(options.verbose).to be true
    end

    it "sets up quiet option" do
      parser = OptionParser.new
      options.define_options(parser)
      parser.parse!(["--quiet"])
      expect(options.verbose).to be false
    end

    it "sets up log file option" do
      parser = OptionParser.new
      options.define_options(parser)
      parser.parse!(["--log", "output.log"])
      expect(options.log_file).to eq "output.log"
    end
  end
end
