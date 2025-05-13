# frozen_string_literal: true

require "spec_helper"
require "integration_helper"

RSpec.describe "Cidr CLI Integration" do
  include IntegrationHelper

  let(:cmd) { "examples/cidr" }

  describe "basic execution" do
    it "processes valid CIDR" do
      with_temp_dir do |dir|
        result = expect_successful_command(cmd, "10.0.0.0/16", temp_dir: dir)
        expected_output = <<~OUTPUT
          ip       : 10.0.0.0/16
          netmask  : 255.255.0.0
          network  : 10.0.0.0
          broadcast: 10.0.255.255
          count    : 65536
          first    : 10.0.0.0
          last     : 10.0.255.255
        OUTPUT
        expect(result[:stdout]).to eq expected_output
        expect(result[:stderr]).to be_empty
      end
    end

    it "fails with invalid CIDR" do
      with_temp_dir do |dir|
        result = expect_failed_command(cmd, "invalid", temp_dir: dir)
        expect(result[:stdout]).to match(/invalid address/)
        expect(result[:status].exitstatus).to eq(1)
        expect(result[:stderr]).to be_empty
      end
    end
  end

  describe "--show-options" do
    it "displays options state" do
      with_temp_dir do |dir|
        result = expect_successful_command(cmd, "--show-options", "10.0.0.0/16", temp_dir: dir)
        expect(result[:stdout]).to match(/-*\nOptions configuration\n-*\n\s*app: cidr\n\s*version: 1.0.0/)
      end
    end

    it "show no error in stderr" do
      with_temp_dir do |dir|
        result = expect_successful_command(cmd, "--show-options", "10.0.0.0/16", temp_dir: dir)
        expect(result[:stderr]).to be_empty
      end
    end
  end

  describe "--log option" do
    let(:log_file) { File.join(Dir.pwd, "log/cidr/cidr.log") }

    it "creates log file with relative path" do
      with_temp_dir do |dir|
        result = expect_successful_command(cmd, "--log-file", "log/cidr/cidr.log", "10.0.0.0/16", temp_dir: dir)
        expect(File.exist?(log_file)).to be true
        expect(result[:stdout]).to match(%r{ip       : 10.0.0.0/16})
        expect(result[:stderr]).to be_empty
      end
    end

    it "logs CIDR processing in the log file" do
      with_temp_dir do |dir|
        expect_successful_command(cmd, "--log-file", "log/cidr/cidr.log", "10.0.0.0/16", temp_dir: dir)
        expect(File.read(log_file)).to match(%r{INFO -- : >>> Run 'Processing CIDR for 10.0.0.0/16'})
      end
    end
  end

  describe "help and version" do
    it "displays help with --help" do
      with_temp_dir do |dir|
        result = expect_successful_command(cmd, "--help", temp_dir: dir)
        expect(result[:stdout]).to match(/cidr v.1.0.0 - Display IP network information/)
        expect(result[:stdout]).to match(%r{Usage: cidr \[options\] <ip/mask>})
        expect(result[:stderr]).to be_empty
      end
    end

    it "displays version with --version" do
      with_temp_dir do |dir|
        result = expect_successful_command(cmd, "--version", temp_dir: dir)
        expect(result[:stdout]).to eq "1.0.0\n"
        expect(result[:stderr]).to be_empty
      end
    end
  end
end
