# frozen_string_literal: true

require "spec_helper"
require "open3"
require "rbconfig"

RSpec.describe ElxApp::Application, "#start" do
  %w[create_app gem_to_markdown update_file_section].each do |name|
    context "with #{name}" do
      let(:executable) { File.expand_path("../../exe/#{name}", __dir__) }
      let(:ruby_command) { [RbConfig.ruby, "-I", File.expand_path("../../lib", __dir__), executable] }

      it "advertises help and version without unused generic groups" do
        stdout, stderr, status = Open3.capture3(*ruby_command, "--help")

        expect(status.success?).to be(true), stderr
        expect(stdout).to include("--help", "--version")
        expect(stdout).not_to include("--verbose", "--quiet", "--log", "--config")
      end

      flags = %w[-V --verbose -q --quiet --log --log-file --log-level -c --config --config-file]
      flags.delete("-c") if name == "create_app"

      flags.each do |flag|
        it "rejects #{flag}" do
          stdout, stderr, status = Open3.capture3(*ruby_command, flag)

          expect(status.success?).to be(false)
          expect(stdout + stderr).to include("invalid option", flag)
        end
      end
    end
  end
end
