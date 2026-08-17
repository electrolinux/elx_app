# frozen_string_literal: true

require "spec_helper"

RSpec.describe ElxApp::RootUtils do
  let(:app_class) do
    Class.new do
      include ElxApp::RootUtils
    end
  end

  describe ".build_basic_sudo_command" do
    it "preserves each application argument without shell concatenation" do
      allow(app_class).to receive(:bundle_exec?).and_return(false)
      stub_const("ARGV", ["--name", "Jean Dupont", "; touch /tmp/unsafe"])

      expect(app_class.send(:build_basic_sudo_command)).to eq(
        ["sudo", $PROGRAM_NAME, "--name", "Jean Dupont", "; touch /tmp/unsafe"]
      )
    end
  end

  describe ".build_rbenv_sudo_command" do
    it "passes the shell script as a single escaped argument" do
      stub_const("ARGV", ["--name", "Jean Dupont"])

      command = app_class.send(:build_rbenv_sudo_command, "bash", "/tmp/a project")

      expect(command.first(6)).to eq(["sudo", "-i", "-u", "root", "bash", "-c"])
      expect(command.last).to include("cd /tmp/a\\ project")
      expect(command.last).to include(Shellwords.join(["bundle", "exec", $PROGRAM_NAME, "--name", "Jean Dupont"]))
    end
  end
end
