# frozen_string_literal: true

require "spec_helper"

RSpec.describe ElxApp::RootUtils do
  let(:app_class) do
    Class.new(ElxApp::Application) do
      include ElxApp::RootUtils

      def run; end
    end
  end

  describe ".sudo_command" do
    it "preserves arguments, the current Ruby and explicit load paths without a bundle" do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("BUNDLE_BIN_PATH").and_return(nil)
      arguments = ["--name", "Jean Dupont", "; touch /tmp/unsafe"]

      command = described_class.sudo_command(program: "exe/my app", argv: arguments, load_paths: ["/tmp/a project"])

      expect(command.first(5)).to eq(%w[sudo -H -- env] + ["PATH=#{File.dirname(RbConfig.ruby)}:#{ENV.fetch("PATH")}"])
      expect(command).to include("GEM_HOME=#{Gem.dir}", "GEM_PATH=#{Gem.path.join(File::PATH_SEPARATOR)}")
      expect(command.last(7)).to eq([RbConfig.ruby, "-I", "/tmp/a project", File.expand_path("exe/my app"), *arguments])
    end

    it "uses the resolved bundle path even when BUNDLE_PATH is not exported" do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("BUNDLE_BIN_PATH").and_return("/tmp/bundle")
      allow(ENV).to receive(:[]).with("BUNDLE_PATH").and_return(nil)
      allow(Bundler).to receive(:bundle_path).and_return(Pathname.new("/tmp/a project/vendor/bundle"))

      command = described_class.sudo_command(program: "exe/app", argv: ["--test"], load_paths: [])

      expect(command).to include("BUNDLE_PATH=/tmp/a project/vendor/bundle", "BUNDLE_FROZEN=true")
      expect(command).to include("BUNDLE_GEMFILE=#{Bundler.default_gemfile}")
      expect(command.last(6)).to eq([
        RbConfig.ruby, Gem.bin_path("bundler", "bundle", Bundler::VERSION), "exec",
        RbConfig.ruby, File.expand_path("exe/app"), "--test"
      ])
    end
  end

  describe ".ensure_root_app" do
    it "starts directly when already root" do
      allow(Process).to receive(:uid).and_return(0)

      expect(app_class.ensure_root_app(argv: ["hello"]).args).to eq(["hello"])
    end

    %w[-h --help -v --version].each do |flag|
      it "handles #{flag} without sudo and propagates the successful exit" do
        allow(Process).to receive(:uid).and_return(1000)
        expect(app_class).not_to receive(:exec)
        argv = [flag]

        expect { app_class.ensure_root_app(argv: argv) }.to raise_error(ElxApp::ExitError) { |e|
          expect(e.status_code).to eq(0)
        }
        expect(argv).to eq([flag])
      end
    end

    it "relaunches using the supplied argv rather than global ARGV" do
      allow(Process).to receive(:uid).and_return(1000)
      argv = ["--name", "Jean Dupont"]
      expect(app_class).to receive(:exec).with(*described_class.sudo_command(argv: argv))

      app_class.ensure_root_app(argv: argv)
    end

    it "does not treat help after -- as an informational option" do
      allow(Process).to receive(:uid).and_return(1000)
      argv = ["--", "--help"]
      expect(app_class).to receive(:exec).with(*described_class.sudo_command(argv: argv))

      app_class.ensure_root_app(argv: argv)
    end

    it "still escalates when --help is consumed as an option value" do
      allow(Process).to receive(:uid).and_return(1000)
      options_class = Class.new(ElxApp::Options) do
        def define_app_options(parser)
          parser.on("--name NAME") { |_name| nil }
        end
      end
      argv = ["--name", "--help"]
      expect(app_class).to receive(:exec).with(*described_class.sudo_command(argv: argv))

      app_class.ensure_root_app(options: options_class.new, argv: argv)

      expect(argv).to eq(["--name", "--help"])
    end
  end
end
