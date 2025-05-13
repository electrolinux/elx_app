# frozen_string_literal: true

require "spec_helper"
require "integration_helper"

RSpec.describe "Helpline CLI Integration" do
  include IntegrationHelper

  let(:cmd) { "examples/options/helpline" }

  describe "basic execution" do
    it "runs with no arguments" do
      with_temp_dir do |dir|
        result = expect_successful_command(cmd, temp_dir: dir)
        expect(result[:stdout]).to eq "Running helpline application...\n"
        expect(result[:stderr]).to be_empty
      end
    end

    it "processes arguments" do
      with_temp_dir do |dir|
        result = expect_successful_command(cmd, "arg1", "arg2", temp_dir: dir)
        output = "Running helpline application...\nArguments given\n - arg1\n - arg2\n"
        expect(result[:stdout]).to eq output
        expect(result[:stderr]).to be_empty
      end
    end
  end

  describe "--show-options" do
    it "displays options state" do
      with_temp_dir do |dir|
        result = expect_successful_command(cmd, "--show-options", "arg1", temp_dir: dir)
        expect(result[:stdout]).to match(/Running helpline application...\nArgument given\n - arg1\n-*\nOptions configuration/)
        expect(result[:stdout]).to match(/app: helpline\n\s+version: 1.2.3/)
        expect(result[:stderr]).to be_empty
      end
    end
  end

  describe "--log option" do
    it "creates log file with relative path" do
      with_temp_dir do |dir|
        result = expect_successful_command(cmd, "--log-file", "log/helpline/helpline.log", "arg1", temp_dir: dir) do
          log_file = File.join(Dir.pwd, "log/helpline/helpline.log")
          expect(File.exist?(log_file)).to be true
        end
        expect(result[:stdout]).to eq "Running helpline application...\nArgument given\n - arg1\n"
        expect(result[:stderr]).to be_empty
      end
    end
  end

  describe "help and version" do
    it "displays help with --help" do
      with_temp_dir do |dir|
        result = expect_successful_command(cmd, "--help", temp_dir: dir)
        expect(result[:stdout]).to match(/helpline v.1.2.3 - show simple helpline usage/)
        expect(result[:stdout]).to match(/Usage: helpline \[options\] \[<args>...\]/)
        expect(result[:stderr]).to be_empty
      end
    end

    it "displays version with --version" do
      with_temp_dir do |dir|
        result = expect_successful_command(cmd, "--version", temp_dir: dir)
        expect(result[:stdout]).to eq "1.2.3\n"
        expect(result[:stderr]).to be_empty
      end
    end
  end
end
