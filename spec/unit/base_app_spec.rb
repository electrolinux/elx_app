# frozen_string_literal: true

require "stringio"

require "elx_app/base_app"

RSpec.describe ElxApp::BaseApp do
  let(:output) { StringIO.new }
  let(:cli) { ElxApp::BaseApp.new([], stdout: output) }

  describe "version" do
    it "displays the gem version" do
      original_stdout = $stdout
      $stdout = StringIO.new
      cli.version
      captured = $stdout.string
      $stdout = original_stdout
      expect(captured).to match("ElxApp version #{ElxApp::VERSION}")
    end
  end

  describe "do" do
    it "performs a task and logs it" do
      cli.do("test")
      expect(output.string).to match(/INFO -- : >>> Run 'Performing task 'test''/)
    end

    it "triggers events" do
      before_event = nil
      after_event = nil
      cli.on_before_do { |_obj, task| before_event = "Before #{task}" }
      cli.on_after_do { |_obj, result| after_event = "After #{result}" }
      cli.do("test")
      expect(before_event).to eq "Before test"
      expect(after_event).to eq "After Completed test"
    end
  end
end
