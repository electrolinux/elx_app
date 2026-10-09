# frozen_string_literal: true

require "optparse"

require "spec_helper"

RSpec.describe ElxApp::Options do
  let(:options_class) do
    Class.new(described_class) do
      protected

      def selected_generics
        %i[output_level log config]
      end
    end
  end
  let(:options) { options_class.new(app: "test", version: "0.3.4") }

  describe "#define_options" do
    it "sets up help option" do
      parser = OptionParser.new
      options.define_options(parser)
      exit_cleanly = raise_error(ElxApp::ExitError) { |error| expect(error.status_code).to eq(0) }
      expect { parser.parse!(["--help"]) }.to exit_cleanly.and output(/Usage: test/).to_stdout
    end

    it "sets up version option" do
      parser = OptionParser.new
      options.define_options(parser)
      exit_cleanly = raise_error(ElxApp::ExitError) { |error| expect(error.status_code).to eq(0) }
      expect { parser.parse!(["--version"]) }.to exit_cleanly.and output(/0.3.4/).to_stdout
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
      parser.parse!(["--log-file", "output.log"])
      expect(options.log_file).to eq "output.log"
    end

    it "sets up default log file if option --log" do
      parser = OptionParser.new
      options.define_options(parser)
      parser.parse!(["--log"])
      expect(options.log_file).to eq options.default_log
    end

    it "sets up log_level option" do
      parser = OptionParser.new
      options.define_options(parser)
      parser.parse!(["--log_level", "info"])
      expect(options.log).to be true
      expect(options.log_level).to eq Logger.const_get("INFO")
    end

    it "raise for incorrect log_level option" do
      parser = OptionParser.new
      options.define_options(parser)
      expect do
        parser.parse!(["--log_level", "WARNING"])
      end.to raise_error(OptionParser::InvalidOption, /--log_level Invalid log level:/)
    end

    it "sets up config option" do
      parser = OptionParser.new
      options.define_options(parser)
      parser.parse!(["--config"])
      expect(options.config).to be true
      expect(options.config_file).to include("test.yml")
    end

    it "sets up config-file option" do
      parser = OptionParser.new
      options.define_options(parser)
      parser.parse!(["--config-file", "custom.yml"])
      expect(options.config_file).to eq "custom.yml"
      expect(options.config).to be true
    end

    it "raise if both verbose and quiet options are given" do
      parser = OptionParser.new
      options.define_options(parser)
      expect do
        parser.parse!(["-V", "-q"])
      end.to raise_error(OptionParser::InvalidOption, /Cannot combine --verbose and --quiet/)
    end

    it "raise if log_file is invalid" do
      parser = OptionParser.new
      options.define_options(parser)
      expect do
        parser.parse!(["--log-file", "/root/not-allowed.log"])
      end.to raise_error(OptionParser::InvalidOption, /Invalid log_file/)
    end

    it "raise if config_file is invalid" do
      parser = OptionParser.new
      options.define_options(parser)
      expect do
        parser.parse!(["--config-file", "/root/not-allowed.yml"])
      end.to raise_error(OptionParser::InvalidOption, /Invalid config_file/)
    end

    it "raises for unwritable config file directory" do
      parser = OptionParser.new
      options.define_options(parser)
      expect do
        parser.parse!(["--config-file", "/root/inaccessible.yml"])
      end.to raise_error(OptionParser::InvalidOption, /Invalid config_file.*not readable or directory is not writable/)
    end

    context "when log_file directory is not writable" do
      it "raises InvalidOption for unwritable log file directory" do
        parser = OptionParser.new
        options.define_options(parser)
        allow(options).to receive(:path_writable?).with("/unwritable").and_return(false)
        expect do
          parser.parse!(["--log-file", "/unwritable/output.log"])
        end.to raise_error(OptionParser::InvalidOption, /--log-file Invalid log_file: /)
      end
    end

    context "when config_file directory is not readable" do
      it "raises InvalidOption for unreadable config file directory" do
        parser = OptionParser.new
        options.define_options(parser)
        allow(options).to receive(:path_readable?).with("/unreadable").and_return(false)
        # allow(options).to receive(:path_writable?).with("/unreadable").and_return(true)
        expect do
          parser.parse!(["--config-file", "/unreadable/custom.yml"])
        end.to raise_error(OptionParser::InvalidOption, /--config-file Invalid config_file: /)
      end
    end

    context "when config_file directory is not writable" do
      it "raises InvalidOption for unwritable config file directory" do
        parser = OptionParser.new
        options.define_options(parser)
        allow(options).to receive(:path_readable?).with("/unwritable").and_return(true)
        allow(options).to receive(:path_writable?).with("/unwritable").and_return(false)
        expect do
          parser.parse!(["--config-file", "/unwritable/custom.yml"])
        end.to raise_error(OptionParser::InvalidOption, /--config-file Invalid config_file: /)
      end
    end

    context "when config is enabled without config_file" do
      it "sets default config_file based on app name and ENV" do
        base_path = ENV.fetch("BASE_PATH", Dir.pwd.chomp)
        parser = OptionParser.new
        options.define_options(parser)
        parser.parse!(["--config"])
        expect(options.config_file).to eq(File.join(base_path, "test.yml"))
        expect(options.config).to be true
      end
    end
  end
end
