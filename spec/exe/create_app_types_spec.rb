# frozen_string_literal: true

require "fileutils"
require "open3"
require "rbconfig"
require "spec_helper"
require "stringio"
require "tmpdir"
require "elx_app"

load File.join(__dir__, "../../exe/create_app")

RSpec.describe ElxApp::CreateApp do
  let(:tmpdir) { Dir.mktmpdir("create_app_types_") }
  let(:target_path) { File.join(tmpdir, "out") }
  let(:prompt) { instance_double(TTY::Prompt) }
  let(:question) { instance_double(TTY::Prompt::Question, required: nil) }
  let(:generic_groups) { [] }
  let(:app_type_choice) { nil }

  before do
    allow(Open3).to receive(:capture2).and_return(["", instance_double(Process::Status, success?: false)])
    allow(prompt).to receive(:ask) { |message, *args, &block| answer_question(message, args, block) }
    allow(prompt).to receive(:select) { |message, *args| choose_for(message, args) }
    allow(prompt).to receive(:multi_select).and_return(generic_groups)
    allow(TTY::Prompt).to receive(:new).and_return(prompt)
  end

  after do
    FileUtils.rm_rf(tmpdir)
  end

  def answer_question(message, args, block)
    block&.call(question)
    opts = args.last.is_a?(Hash) ? args.last : {}
    default = opts[:default]
    return default unless default.nil? || default.to_s.empty?

    case message.to_s
    when /Application name/ then "prompted_app"
    when /Gem author name/ then "Test Author"
    when /Gem author email/ then "test@example.com"
    when /Copyright name/ then "Test Copyright"
    when /Where to generate/ then target_path
    else "Prompted usage line"
    end
  end

  def choose_for(message, args)
    opts = args.last.is_a?(Hash) ? args.last : {}
    picked = message.to_s.match?(/Application type/) ? app_type_choice : nil
    picked || opts[:default] || args.first.first
  end

  def start_app(*argv, chdir: tmpdir)
    original = $stdout
    $stdout = StringIO.new
    Dir.chdir(chdir) { ElxApp::CreateApp.new.start(argv) }
    $stdout.string
  ensure
    $stdout = original
  end

  def elx_lib
    File.expand_path("../../lib", __dir__)
  end

  def single_file
    File.join(target_path, "demo_app", "demo_app.rb")
  end

  def gem_root
    File.join(target_path, "demo_app")
  end

  def gem_exe
    File.join(gem_root, "exe", "demo_app")
  end

  def gem_command
    [RbConfig.ruby, "-I", elx_lib, "-I", File.join(gem_root, "lib"), gem_exe]
  end

  describe "single file applications" do
    it "generates an executable script in an application subfolder by default" do
      output = start_app("--type", "single_file", "--path", target_path, "demo_app")

      expect(output).to include("Created:", single_file)
      expect(File).to exist(single_file)
      expect(File).not_to exist(File.join(target_path, "demo_app", "exe"))
      expect(File.stat(single_file).mode & 0o777).to eq(0o755)
      script = File.read(single_file)
      expect(script)
        .to start_with("#!/usr/bin/env ruby\n# frozen_string_literal: true\n\nrequire \"elx_app\"\n")
      expect(script).not_to include("# Copyright")
      expect(script).to include("module DemoApp", "class App < ElxApp::Application")
    end

    it "writes the copyright header with the git user name" do
      success = instance_double(Process::Status, success?: true)
      allow(Open3).to receive(:capture2).with("git", "config", "--get", "user.name")
                                        .and_return(["Jane Doe\n", success])
      start_app("--type", "single_file", "--path", target_path, "demo_app")

      expect(File.read(single_file)).to start_with(
        "#!/usr/bin/env ruby\n# frozen_string_literal: true\n\n" \
        "# Copyright (c) #{Time.now.year} Jane Doe\n\nrequire \"elx_app\"\n"
      )
    end

    it "uses an explicit copyright name with --copyright NAME" do
      start_app("--type", "single_file", "--copyright", "Jane Doe", "--path", target_path, "demo_app")

      expect(File.read(single_file)).to include("# Copyright (c) #{Time.now.year} Jane Doe")
    end

    it "omits the copyright header with --no-copyright" do
      success = instance_double(Process::Status, success?: true)
      allow(Open3).to receive(:capture2).with("git", "config", "--get", "user.name")
                                        .and_return(["Jane Doe\n", success])
      start_app("--type", "single_file", "--no-copyright", "--path", target_path, "demo_app")

      expect(File.read(single_file)).not_to include("# Copyright")
    end

    it "runs the generated single file script" do
      start_app("--type", "single_file", "--path", target_path, "demo_app")

      stdout, stderr, status = Open3.capture3(RbConfig.ruby, "-I", elx_lib, single_file)
      expect(status.success?).to be(true), stderr
      expect(stdout).to eq("Hello from DemoApp!\n")
    end

    it "runs the single file script with selected generic groups" do
      allow(prompt).to receive(:multi_select).and_return(%i[output_level])
      start_app("--type", "single_file", "--path", target_path, "demo_app")
      command = [RbConfig.ruby, "-I", elx_lib, single_file]

      stdout, stderr, status = Open3.capture3(*command, "--verbose")
      expect(status.success?).to be(true), stderr
      expect(stdout).to eq("Hello from DemoApp!\nAdditional details from DemoApp.\n")
    end

    it "writes the script directly in the target path with --flat" do
      output = start_app("--type", "single_file", "--flat", "--path", target_path, "demo_app")
      flat_file = File.join(target_path, "demo_app.rb")

      expect(output).to include("Created:", flat_file)
      expect(File).to exist(flat_file)
      expect(File).not_to exist(File.join(target_path, "demo_app"))
    end

    it "implies single_file when --flat is given without --type" do
      start_app("--flat", "--path", target_path, "demo_app")

      expect(File).to exist(File.join(target_path, "demo_app.rb"))
    end

    it "rejects --flat with another application type" do
      expect { start_app("--type", "exe_lib", "--flat", "--path", target_path, "demo_app") }
        .to raise_error(ElxApp::Error, /--flat is only available for single file applications/)
    end
  end

  describe "gem applications" do
    it "generates the gem layout and executable" do
      output = start_app("--type", "gem", "--path", target_path, "demo_app")
      files = %w[
        Gemfile Rakefile demo_app.gemspec README.md LICENSE.txt
        lib/demo_app.rb lib/demo_app/version.rb lib/demo_app/options.rb
        lib/demo_app/config.rb lib/demo_app/app.rb exe/demo_app
      ]

      expect(output).to include("Created:", gem_exe, "Next steps:", "bundle install")
      files.each { |path| expect(File).to exist(File.join(gem_root, path)) }
      expect(File.stat(gem_exe).mode & 0o777).to eq(0o755)
    end

    it "writes copyright headers using the gem author" do
      start_app("--type", "gem", "--path", target_path, "demo_app")
      copyright = "# Copyright (c) #{Time.now.year} Test Author"
      lib_files = %w[
        lib/demo_app.rb lib/demo_app/version.rb lib/demo_app/options.rb
        lib/demo_app/config.rb lib/demo_app/app.rb
      ]

      lib_files.each do |path|
        expect(File.read(File.join(gem_root, path)))
          .to start_with("# frozen_string_literal: true\n\n#{copyright}\n")
      end
      expect(File.read(gem_exe))
        .to start_with("#!/usr/bin/env ruby\n# frozen_string_literal: true\n\n#{copyright}\n")
      expect(File.read(File.join(gem_root, "lib", "demo_app", "app.rb"))).not_to include("didier Belot")
    end

    it "omits the copyright header with --no-copyright but keeps the gem author" do
      start_app("--type", "gem", "--no-copyright", "--path", target_path, "demo_app")

      expect(File.read(gem_exe)).not_to include("# Copyright")
      expect(File.read(File.join(gem_root, "demo_app.gemspec"))).to include('spec.authors = ["Test Author"]')
    end

    it "uses an explicit copyright name over the gem author" do
      start_app("--type", "gem", "--copyright", "Jane Doe", "--path", target_path, "demo_app")

      expect(File.read(gem_exe)).to include("# Copyright (c) #{Time.now.year} Jane Doe")
      expect(File.read(File.join(gem_root, "demo_app.gemspec"))).to include('spec.authors = ["Test Author"]')
    end

    it "writes gemspec metadata and license files" do
      start_app("--type", "gem", "--path", target_path, "demo_app")
      gemspec = File.read(File.join(gem_root, "demo_app.gemspec"))

      expect(gemspec).to include(
        'spec.name = "demo_app"', 'spec.authors = ["Test Author"]', 'spec.email = ["test@example.com"]',
        'spec.description = "Prompted usage line (built with ElxApp)"',
        'spec.executables = ["demo_app"]', 'spec.add_dependency "elx_app"'
      )
      expect(File.read(gem_exe)).to include('require "demo_app"', "VERSION = DemoApp::VERSION")
      expect(File.read(File.join(gem_root, "LICENSE.txt")))
        .to include("Copyright (c) #{Time.now.year} Test Author")
    end

    it "loads the generated gemspec" do
      start_app("--type", "gem", "--path", target_path, "demo_app")
      spec = Dir.chdir(gem_root) { Gem::Specification.load("demo_app.gemspec") }

      expect(spec.name).to eq("demo_app")
      expect(spec.version.to_s).to eq("0.1.0")
      expect(spec.executables).to eq(["demo_app"])
      expect(spec.dependencies.map(&:name)).to include("elx_app")
    end

    it "runs the generated gem executable" do
      start_app("--type", "gem", "--path", target_path, "demo_app")

      stdout, stderr, status = Open3.capture3(*gem_command)
      expect(status.success?).to be(true), stderr
      expect(stdout).to eq("Hello from DemoApp!\n")
    end

    it "exposes help on the generated gem executable" do
      start_app("--type", "gem", "--path", target_path, "demo_app")

      help, errors, status = Open3.capture3(*gem_command, "--help")
      expect(status.success?).to be(true), errors
      expect(help).to include("--help", "--version")
    end

    it "uses git config author and email defaults for the gemspec" do
      success = instance_double(Process::Status, success?: true)
      allow(Open3).to receive(:capture2).with("git", "config", "--get", "user.name")
                                        .and_return(["Jane Doe\n", success])
      allow(Open3).to receive(:capture2).with("git", "config", "--get", "user.email")
                                        .and_return(["jane@example.com\n", success])
      start_app("--type", "gem", "--path", target_path, "demo_app")

      expect(File.read(File.join(gem_root, "demo_app.gemspec")))
        .to include('spec.authors = ["Jane Doe"]', 'spec.email = ["jane@example.com"]')
      expect(File.read(gem_exe)).to include("# Copyright (c) #{Time.now.year} Jane Doe")
    end

    context "when the gem type is selected interactively" do
      let(:app_type_choice) { "basic gem (using bundler)" }

      it "asks for gem metadata and writes it to the gemspec" do
        start_app("--path", target_path, "demo_app")

        expect(File.read(File.join(gem_root, "demo_app.gemspec")))
          .to include('spec.authors = ["Test Author"]', 'spec.email = ["test@example.com"]')
      end
    end
  end
end
