# frozen_string_literal: true

require "logger"
require "tmpdir"
require "tty-prompt"

require "spec_helper"

require "elx_app/prompt"

RSpec.describe ElxApp::Prompt do
  let(:logger) { instance_double(Logger) }
  let(:prompt) { described_class.new(logger: logger) }
  let(:tty_prompt) { instance_double(TTY::Prompt) }

  before do
    allow(TTY::Prompt).to receive(:new).and_return(tty_prompt)
    allow(logger).to receive(:debug)
  end

  describe "#initialize" do
    it "initializes TTY::Prompt with default settings" do
      expect(TTY::Prompt).to receive(:new)
      described_class.new
    end

    it "sets logger if provided" do
      expect(prompt.logger).to eq(logger)
    end
  end

  describe "#ask" do
    it "prompts for input and logs the question" do
      expect(tty_prompt).to receive(:ask).with("Enter value:", default: nil).and_return("test")
      expect(logger).to receive(:debug).with(/Prompting: Enter value:/)
      expect(prompt.ask("Enter value:", default: nil)).to eq("test")
    end

    it "handles default value" do
      expect(tty_prompt).to receive(:ask).with("Enter name:", default: "default").and_return("default")
      expect(prompt.ask("Enter name:", default: "default")).to eq("default")
    end
  end

  describe "#yes?" do
    it "prompts for yes/no and logs the question" do
      expect(tty_prompt).to receive(:yes?).with("Confirm?", default: nil).and_return(true)
      expect(logger).to receive(:debug).with(/Prompting: Confirm\?/)
      expect(prompt.yes?("Confirm?", default: nil)).to be true
    end
  end

  describe "#select" do
    it "prompts for yes/no and logs the question" do
      question = "Please choose"
      items = %w[One Two Three]
      expect(tty_prompt).to receive(:select).with(question, items).and_return("Two")
      expect(logger).to receive(:debug).with(/Prompting: Please choose/)
      expect(prompt.select(question, items)).to eq "Two"
    end
  end
end
