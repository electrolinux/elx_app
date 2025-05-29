# frozen_string_literal: true

require "rainbow"

require "spec_helper"
require "elx_app/display"

module ElxApp
  RSpec.describe Display do
    let(:display) { described_class.new }
    let(:debug_lvl) { described_class.const_get("DEBUG") }
    let(:verbose_lvl) { described_class.const_get("VERBOSE") }
    let(:info_lvl) { described_class.const_get("INFO") }
    let(:quiet_lvl) { described_class.const_get("QUIET") }

    before do
      Rainbow.enabled = true # Ensure colors are applied in tests
    end

    describe "#initialize(level: INFO)" do
      it "provide a default INFO verbosity level" do
        level = display.class.const_get("INFO")
        expect(display.level).to eq level
      end

      it "raise ArgumentError if verbosity level is incorrect" do
        expect { described_class.new(level: "WARNING") }.to raise_error(ArgumentError)
      end

      it "coerce verbosity level" do
        disp = described_class.new
        disp.level = "debug"
        expect(disp.level).to eq display.class.const_get("DEBUG")
      end
    end

    describe "#output(verbosity, message = nil, color: false)" do
      it "require a verbosity and a message" do
        expect { display.output(info_lvl, "Hello Rspec") }.to output(/Hello Rspec/).to_stdout
      end

      it "add default color by level if color: true" do
        expect do
          display.output(info_lvl, "Colored", color: true)
        end.to output(/\e\[3.*/).to_stdout
      end

      it "try to use given color if color: is not a Boolean" do
        expect do
          display.output(info_lvl, "Custom colored", color: :magenta)
        end.to output(/\e\[3.*/).to_stdout
      end

      it "use default color if given color: is not a Boolean or color code" do
        expect do
          display.output(info_lvl, "Custom colored", color: :not_a_color)
        end.to output(/\e\[3.*/).to_stdout
      end

      it "accept a block if message = nil" do
        expect { display.output(info_lvl) { "From block" } }.to output(/From block/).to_stdout
      end

      it "output nothing if verbosity < @level" do
        expect { display.output(debug_lvl, "debug?") }.not_to output.to_stdout
      end

      it "abstain adding color if message already contains color" do
        message = Rainbow("Red message").red
        expect { display.info(message, color: true) }.to output("#{message}\n").to_stdout
      end
    end

    describe "#quiet(message = nil, color: false)" do
      let(:disp) { described_class.new(level: quiet_lvl) }

      it "output if @level == QUIET" do
        expect { disp.quiet("Quiet message") }.to output(/Quiet message/).to_stdout
      end

      it "output nothing if @level <> QUIET" do
        expect { disp.info("Info") }.not_to output.to_stdout
      end
    end

    describe "#info(message = nil, color: false)" do
      it "output if @level >= INFO" do
        expect { display.quiet("Quiet message") }.to output(/Quiet message/).to_stdout
      end

      it "output nothing if @level < INFO" do
        expect { display.verbose("Verbose?") }.not_to output.to_stdout
      end
    end

    describe "#verbose(message = nil, color: false)" do
      let(:disp) { described_class.new(level: verbose_lvl) }

      it "output if @level >= VERBOSE" do
        expect { display.quiet("Quiet message") }.to output(/Quiet message/).to_stdout
      end

      it "output nothing if @level < VERBOSE" do
        expect { display.debug("Debug?") }.not_to output.to_stdout
      end
    end

    describe "#debug(message = nil, color: false)" do
      let(:disp) { described_class.new(level: debug_lvl) }

      it "output all verbosity levels" do
        expect { display.quiet("Quiet message") }.to output(/Quiet message/).to_stdout
      end
    end

    describe "#critical('Something critical')" do
      it "output 'Something critical'" do
        msg = "Something critical"
        disp = described_class.new(level: "DEBUG")
        expect { disp.critical(msg) }.to output(/#{msg}/).to_stdout
      end
    end

    describe "#report" do
      it "return copy of report" do
        title = "First title"
        disp = described_class.new(level: "DEBUG")
        expect { disp.title1(title, report: true) }.to output(/#{title}/).to_stdout
        expect(disp.report).to include(/#{title}/)
      end
    end

    describe "#clear_report" do
      it "empty current report" do
        title = "First title"
        disp = described_class.new
        disp.title1(title, report: true)
        expect(disp.report).to include(/#{title}/)
        disp.clear_report
        expect(disp.report).to be_a(Array)
        expect(disp.report).to be_empty
      end
    end

    describe "#title2" do
      it "display second level title" do
        title = "Second level title"
        disp = described_class.new
        expect { disp.title2(title) }.to output(/#{title}/).to_stdout
      end
    end

    describe "#title3" do
      it "display third level title" do
        title = "Third level title"
        disp = described_class.new
        expect { disp.title3(title) }.to output(/#{title}/).to_stdout
      end
    end

    describe "#list" do
      it "display a list of items" do
        items = %w[One Two Three]
        disp = described_class.new
        expect { disp.list(items) }.to output("- One\n- Two\n- Three\n").to_stdout
      end
    end

    describe "#table" do
      it "display a table from items in text format" do
        items = [
          %w[Jane 25],
          %w[John 32]
        ]
        expected = "name | age\n-----|----\nJane | 25\nJohn | 32\n"
        disp = described_class.new
        expect { disp.table(items, headers: %w[name age]) }.to output(expected).to_stdout
      end

      it "display a table from items in markdown format" do
        items = [
          %w[Jane 25],
          %w[John 32]
        ]
        expected = "name | age\n--- | ---\nJane | 25\nJohn | 32\n"
        disp = described_class.new
        expect { disp.table(items, headers: %w[name age], format: :markdown) }.to output(expected).to_stdout
      end
    end

    describe "#note" do
      context "when using VERBOSE output_mode" do
        it "display a text note" do
          message = "This is important!"
          disp = described_class.new(level: "VERBOSE")
          expect { disp.note(message) }.to output(/#{message}/).to_stdout
        end

        it "display a text note in markdown format" do
          message = "This is important!"
          disp = described_class.new(level: "VERBOSE")
          expect { disp.note(message, format: :markdown) }.to output("> **Note**: #{message}\n").to_stdout
        end
      end

      context "when not in VERBOSE output_node" do
        it "display nothing" do
          message = "Won't be displayed"
          disp = described_class.new
          expect(disp.note(message)).to be_nil
        end
      end
    end

  end
end
