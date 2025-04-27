# frozen_string_literal: true

require "spec_helper"
require "support/integration_helper"

RSpec.describe "Cidr CLI Integration" do
  include IntegrationHelper

  let(:cmd) { "examples/cidr" }

  describe "basic execution" do
    it "processes valid CIDR" do
      result = expect_successful_command(cmd, "10.0.0.0/16")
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

    it "fails with invalid CIDR" do
      result = expect_failed_command(cmd, "invalid")
      expect(result[:stdout]).to match(/invalid address/)
      expect(result[:status].exitstatus).to eq(1)
      expect(result[:stderr]).to be_empty
    end
  end

  describe "--show-options" do
    it "displays options state" do
      result = expect_successful_command(cmd, "--show-options", "10.0.0.0/16")
      expect(result[:stdout]).to match(%r{ip       : 10.0.0.0/16\nnetmask  : 255.255.0.0\nnetwork  : 10.0.0.0\nbroadcast: 10.0.255.255})
      expect(result[:stdout]).to match(/---- options.*\n\s*app: cidr\n\s*version: 1.0.0/)
      expect(result[:stderr]).to be_empty
    end
  end

  describe "--log option" do
    it "creates log file with relative path" do
      result = expect_successful_command(cmd, "--log-file", "log/cidr/cidr.log", "10.0.0.0/16") do
        log_file = File.join(Dir.pwd, "log/cidr/cidr.log")
        expect(File.exist?(log_file)).to be true
        expect(File.read(log_file)).to match(%r{INFO -- : >>> Run 'Processing CIDR for 10.0.0.0/16'})
      end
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

  describe "help and version" do
    it "displays help with --help" do
      result = expect_successful_command(cmd, "--help")
      expect(result[:stdout]).to match(/cidr v.1.0.0 - Display IP network information/)
      expect(result[:stdout]).to match(%r{Usage: cidr \[options\] <ip/mask>})
      expect(result[:stderr]).to be_empty
    end

    it "displays version with --version" do
      result = expect_successful_command(cmd, "--version")
      expect(result[:stdout]).to eq "1.0.0\n"
      expect(result[:stderr]).to be_empty
    end
  end
end
