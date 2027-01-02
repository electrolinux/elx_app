# frozen_string_literal: true

require "fileutils"
require "optparse"
require "open3"
require "rbconfig"
require "spec_helper"
require "stringio"
require "tmpdir"
require "elx_app"

load File.join(__dir__, "../../exe/create_app")

RSpec.describe ElxApp::CreateApp do
  let(:tmpdir) { Dir.mktmpdir("create_app_") }
  let(:target_path) { File.join(tmpdir, "out") }
  let(:prompt) { instance_double(TTY::Prompt) }
  let(:question) { instance_double(TTY::Prompt::Question, required: nil) }
  let(:options_kind) { nil }
  let(:config_kind) { nil }
  let(:generic_groups) { [] }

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
    picked = if message.to_s.match?(/Application type/)
               nil
             elsif message.to_s.include?("Options")
               options_kind
             else
               config_kind
             end
    picked || opts[:default] || args.first.first
  end

  def start_app(*argv, chdir: tmpdir)
    Dir.chdir(chdir) { capture_stdout { described_class.new.start(argv) } }
  end

  def capture_stdout
    original = $stdout
    $stdout = StringIO.new
    yield
    $stdout.string
  ensure
    $stdout = original
  end

  def lib_file(name)
    File.join(target_path, "demo_app", "lib", "demo_app", name)
  end

  def exe_file
    File.join(target_path, "demo_app", "exe", "demo_app")
  end

  def define_custom_option!
    path = lib_file("options.rb")
    content = File.read(path)
    updated = content.sub(
      /^      raise ElxApp::ExitError\.new\(1, "Define at least one option in:.*\)$/,
      '      parser.on("--custom-option TEXT", "Custom option") { |text| @custom_option = text }'
    )
    raise "custom options placeholder not found" if updated == content

    File.write(path, updated)
  end

  describe "#run" do
    ["standard (ElxApp::Options)", "custom subclass"].each do |kind|
      context "when selecting all generic groups for #{kind}" do
        let(:options_kind) { kind }
        let(:generic_groups) { %i[output_level log config] }

        it "passes the prompted selection to both generated classes" do
          expect(prompt).to(receive(:multi_select).once { generic_groups })
          start_app("--path", target_path, "demo_app")
          define_custom_option! if options_kind == "custom subclass"

          expect(File.read(lib_file("options.rb"))).to include("def selected_generics", generic_groups.inspect)
          expect(File.read(lib_file("app.rb"))).to include("def use_generics", generic_groups.inspect)
          stdout, stderr, status = Open3.capture3(
            RbConfig.ruby, "-I", File.expand_path("../../lib", __dir__), exe_file, "--verbose"
          )
          expect(status.success?).to be(true), stderr
          expect(stdout).to eq("Hello from DemoApp!\nAdditional details from DemoApp.\n")
        end
      end

      context "when running a generated #{kind} executable" do
        let(:options_kind) { kind }
        let(:config_kind) { kind == "custom subclass" ? "custom subclass" : nil }

        it "runs and exposes no unused generic flags" do
          start_app("--path", target_path, "demo_app")
          define_custom_option! if options_kind == "custom subclass"
          command = [RbConfig.ruby, "-I", File.expand_path("../../lib", __dir__), exe_file]
          stdout, stderr, status = Open3.capture3(*command)
          expect(status.success?).to be(true), stderr
          expect(stdout).to eq("Hello from DemoApp!\n")

          help, errors, help_status = Open3.capture3(*command, "--help")
          expect(help_status.success?).to be(true), errors
          expect(help).to include("--help", "--version")
          expect(help).not_to include("--verbose", "--quiet", "--log", "--config")
        end
      end
    end

    it "generates the standard skeleton under --path" do
      output = start_app("--path", target_path, "demo_app")

      expect(output).to include("Created:", lib_file("app.rb"), exe_file)
      expect(File.read(lib_file("app.rb"))).to include(
        "module DemoApp", "class App < ElxApp::Application", 'puts "Hello from DemoApp!"'
      )
      expect(File.read(lib_file("options.rb"))).to include("Options = ElxApp::Options")
      expect(File.read(lib_file("config.rb"))).to include("Config = ElxApp::Config")
    end

    it "writes copyright headers using the git user name" do
      success = instance_double(Process::Status, success?: true)
      allow(Open3).to receive(:capture2).with("git", "config", "--get", "user.name")
                                        .and_return(["Jane Doe\n", success])
      start_app("--path", target_path, "demo_app")
      copyright = "# Copyright (c) #{Time.now.year} Jane Doe"

      %w[app.rb options.rb config.rb].each do |name|
        expect(File.read(lib_file(name))).to start_with("# frozen_string_literal: true\n\n#{copyright}\n")
      end
      expect(File.read(exe_file)).to start_with("#!/usr/bin/env ruby\n# frozen_string_literal: true\n\n#{copyright}\n")
    end

    it "omits copyright headers when no user name is configured" do
      start_app("--path", target_path, "demo_app")

      [lib_file("app.rb"), exe_file].each do |path|
        expect(File.read(path)).not_to include("# Copyright")
      end
      expect(File.read(lib_file("app.rb"))).to start_with("# frozen_string_literal: true\n\nrequire \"elx_app\"\n")
      expect(File.read(exe_file))
        .to start_with("#!/usr/bin/env ruby\n# frozen_string_literal: true\n\nrequire \"elx_app\"\n")
    end

    it "adds a copyright header with an explicit --copyright name" do
      start_app("--path", target_path, "--copyright", "Jane Doe", "demo_app")

      expect(File.read(lib_file("app.rb"))).to include("# Copyright (c) #{Time.now.year} Jane Doe")
      expect(File.read(exe_file)).to include("# Copyright (c) #{Time.now.year} Jane Doe")
    end

    it "prompts for a copyright name when --copyright has no name or default" do
      start_app("--path", target_path, "demo_app", "--copyright")

      expect(File.read(lib_file("app.rb"))).to include("# Copyright (c) #{Time.now.year} Test Copyright")
    end

    it "uses the git user name for --copyright without prompting" do
      success = instance_double(Process::Status, success?: true)
      allow(Open3).to receive(:capture2).with("git", "config", "--get", "user.name")
                                        .and_return(["Jane Doe\n", success])
      expect(prompt).not_to receive(:ask).with(/Copyright name/)
      start_app("--path", target_path, "demo_app", "--copyright")

      expect(File.read(lib_file("app.rb"))).to include("# Copyright (c) #{Time.now.year} Jane Doe")
    end

    it "omits copyright headers with --no-copyright even when a user name is configured" do
      success = instance_double(Process::Status, success?: true)
      allow(Open3).to receive(:capture2).with("git", "config", "--get", "user.name")
                                        .and_return(["Jane Doe\n", success])
      start_app("--path", target_path, "--no-copyright", "demo_app")

      expect(File.read(lib_file("app.rb"))).not_to include("# Copyright")
      expect(File.read(exe_file)).not_to include("# Copyright")
    end

    it "generates an executable entry point using the prompted usage line" do
      start_app("--path", target_path, "demo_app")

      executable = File.read(exe_file)
      expect(executable).to start_with("#!/usr/bin/env ruby\n")
      expect(executable).to include(%(require_relative "../lib/demo_app/app"))
      expect(executable).to include('USAGE_LINE = "Prompted usage line"')
      expect(executable).to include("main if File.basename($PROGRAM_NAME) == File.basename(__FILE__)")
      expect(File.stat(exe_file).mode & 0o777).to eq(0o755)
    end

    it "wires the generated executable to the application class" do
      start_app("--path", target_path, "demo_app")

      executable = File.read(exe_file)
      expect(executable).to include("config = DemoApp::Config.new({}, app: ME)")
      expect(executable).to include("rescue ElxApp::ExitError => e")
    end

    context "when custom classes are selected" do
      let(:options_kind) { "custom subclass" }
      let(:config_kind) { "custom subclass" }

      it "generates Options and Config subclasses" do
        start_app("--path", target_path, "demo_app")

        expect(File.read(lib_file("options.rb"))).to include("class Options < ElxApp::Options")
        expect(File.read(lib_file("config.rb"))).to include("class Config < ElxApp::Config")
      end

      it "guides the developer until an option is defined" do
        start_app("--path", target_path, "demo_app")
        command = [RbConfig.ruby, "-I", File.expand_path("../../lib", __dir__), exe_file]

        _stdout, stderr, status = Open3.capture3(*command)
        expect(status.exitstatus).to eq(1)
        expect(stderr).to include(
          "Define at least one option in:", File.join("lib", "demo_app", "options.rb"), "(line "
        )
      end

      it "runs and exposes the developer option once define_app_options is implemented" do
        start_app("--path", target_path, "demo_app")
        define_custom_option!
        command = [RbConfig.ruby, "-I", File.expand_path("../../lib", __dir__), exe_file]

        stdout, stderr, status = Open3.capture3(*command)
        expect(status.success?).to be(true), stderr
        expect(stdout).to eq("Hello from DemoApp!\n")

        help, errors, help_status = Open3.capture3(*command, "--help")
        expect(help_status.success?).to be(true), errors
        expect(help).to include("--custom-option TEXT", "--help", "--version")
      end
    end

    it "rejects an unknown application type" do
      expect { start_app("--type", "unknown", "--path", target_path, "demo_app") }
        .to raise_error(ElxApp::Error, /Unknown application type: unknown/)
    end

    it "prompts for a missing application name and target path" do
      output = Dir.chdir(tmpdir) { capture_stdout { described_class.new.start([]) } }

      expect(output).to include("Created:")
      expect(File).to exist(File.join(tmpdir, "prompted_app", "lib", "prompted_app", "app.rb"))
    end

    it "refuses an application name with unsupported characters" do
      expect { start_app("--path", target_path, "bad name") }
        .to raise_error(ElxApp::Error, /Invalid application name: bad name/)
    end

    it "refuses an application name made of blanks" do
      expect { start_app("--path", target_path, "   ") }
        .to raise_error(ElxApp::Error, /Application name is required/)
    end

    it "refuses to overwrite an existing skeleton" do
      start_app("--path", target_path, "demo_app")

      expect { start_app("--path", target_path, "demo_app") }
        .to raise_error(ElxApp::Error, /Refusing to overwrite existing files/)
    end

    context "when the current directory is an ElxApp repository" do
      let(:repo) { File.join(tmpdir, "repo") }

      before do
        FileUtils.mkdir_p(File.join(repo, "lib", "elx_app"))
        File.write(File.join(repo, "elx_app.gemspec"), "")
        File.write(File.join(repo, "Gemfile"), "")
      end

      it "honors --path inside a repository" do
        start_app("--path", target_path, "demo_app", chdir: repo)

        expect(File).to exist(exe_file)
        expect(File).not_to exist(File.join(repo, "created_apps", "demo_app"))
      end

      it "generates into created_apps at the repository root by default" do
        start_app("repo_app", chdir: repo)

        expect(File).to exist(File.join(repo, "created_apps", "repo_app", "exe", "repo_app"))
        expect(File).not_to exist(File.join(repo, "examples", "created_apps", "repo_app"))
        expect(File).not_to exist(target_path)
      end
    end
  end

  describe "repository detection" do
    it "accepts a directory holding the ElxApp gem files" do
      expect(elx_app_repo_root?(File.expand_path("../..", __dir__))).to be(true)
    end

    it "rejects a directory without the ElxApp gem files" do
      expect(elx_app_repo_root?(tmpdir)).to be(false)
    end
  end

  describe ElxApp::CreateAppOptions do
    def parse_options(*argv)
      options = described_class.new
      parser = OptionParser.new
      options.define_options(parser)
      parser.parse!(argv)
      options
    end

    it "lists application options before common options" do
      parser = OptionParser.new
      described_class.new.define_options(parser)

      expect(parser.to_s).to match(
        /Options:.*--path PATH.*--type TYPE.*--flat.*--copyright \[NAME\].*--no-copyright.*Common options:.*--help/m
      )
    end

    it "parses copyright options into explicit states" do
      expect(parse_options("--copyright", "Jane Doe"))
        .to have_attributes(copyright: true, copyright_name: "Jane Doe")
      expect(parse_options("-c")).to have_attributes(
        copyright: true, copyright_name: ElxApp::CreateAppMetadata::DEFAULT_COPYRIGHT_NAME
      )
      expect(parse_options("--no-copyright").copyright).to be(false)
    end

    it "describes its purpose in the default usage" do
      expect(described_class.new.default_usage).to start_with("Generate a new ElxApp-based application skeleton.")
    end

    it "does not add generic option groups" do
      expect(described_class.new.send(:selected_generics)).to eq([])
    end
  end

  describe ElxApp::CreateAppScaffold do
    describe ".module_name_for" do
      it "camelizes the application name" do
        expect(described_class.module_name_for("my_tools")).to eq("MyTools")
      end
    end

    describe ".validate_app_name!" do
      it "returns the trimmed name" do
        expect(described_class.validate_app_name!(" demo_app ")).to eq("demo_app")
      end

      it "rejects a blank name" do
        expect { described_class.validate_app_name!("  ") }
          .to raise_error(ElxApp::Error, /Application name is required/)
      end

      it "rejects a name with unsupported characters" do
        expect { described_class.validate_app_name!("my/app") }
          .to raise_error(ElxApp::Error, %r{Invalid application name: my/app})
      end
    end

    describe ".validate_app_type!" do
      it "accepts the supported application types" do
        expect(described_class.validate_app_type!("gem")).to eq("gem")
      end

      it "rejects unknown application types" do
        expect { described_class.validate_app_type!("unknown") }
          .to raise_error(ElxApp::Error, /Unknown application type: unknown/)
      end
    end

    describe ".build_paths" do
      it "builds the single file path in its application folder" do
        expect(described_class.build_paths(File.join(tmpdir, "demo"), "demo", "single_file"))
          .to eq(single_file_rb: File.join(tmpdir, "demo", "demo.rb"))
      end

      it "builds the gem layout paths" do
        paths = described_class.build_paths(File.join(tmpdir, "demo"), "demo", "gem")

        expect(paths).to include(
          gemfile: File.join(tmpdir, "demo", "Gemfile"),
          gemspec: File.join(tmpdir, "demo", "demo.gemspec"),
          lib_rb: File.join(tmpdir, "demo", "lib", "demo.rb"),
          version_rb: File.join(tmpdir, "demo", "lib", "demo", "version.rb"),
          exe_rb: File.join(tmpdir, "demo", "exe", "demo")
        )
      end
    end

    describe ".ensure_paths_do_not_exist!" do
      it "accepts paths that do not exist yet" do
        paths = { app_rb: File.join(tmpdir, "lib", "demo", "app.rb") }

        expect { described_class.ensure_paths_do_not_exist!(paths) }.not_to raise_error
      end
    end

    describe "templates" do
      let(:custom_template_data) do
        config = {
          "usage_line" => "Demo app",
          "generic_groups" => %i[output_level config],
          "options_kind" => "custom subclass",
          "config_kind" => "custom subclass",
          "copyright_holder" => "Test Author"
        }
        ElxApp::CreateAppTemplateData.build("Demo", "demo_app", config)
      end

      it "packages every Mustache template in Manifest.txt" do
        repo_root = File.expand_path("../..", __dir__)
        manifest = File.readlines(File.join(repo_root, "Manifest.txt"), chomp: true)
        templates = Dir.glob(File.join(described_class::TEMPLATES_DIR, "**", "*.mustache"))

        expect(templates).not_to be_empty
        templates.each do |template|
          expect(manifest).to include(template.delete_prefix("#{repo_root}/"))
        end
      end

      it "renders a single file application skeleton with the selected groups" do
        content = described_class.render_template("single_file.rb.mustache", custom_template_data)

        expect(content).to include(
          "# Copyright (c) #{Time.now.year} Test Author",
          "module Demo", "class Options < ElxApp::Options", "def define_app_options(parser)",
          "raise ElxApp::ExitError.new(1, \"Define at least one option in:\\n\#{__FILE__} (line \#{__LINE__})\")",
          "[:output_level, :config]", "class Config < ElxApp::Config",
          "class App < ElxApp::Application", "config.get(\"message\"", "ElxApp::Display.new"
        )
        expect(content).not_to match(/[ \t]+$/)
      end
    end

    describe ".generation_base_dir" do
      it "prefers an explicit path inside a repository" do
        base = described_class.generation_base_dir({ "target_path" => target_path }, repo_mode: true)

        expect(base).to eq(target_path)
      end

      it "uses the configured target outside a repository" do
        base = described_class.generation_base_dir({ "target_path" => target_path }, repo_mode: false)

        expect(base).to eq(target_path)
      end

      it "uses created_apps at the repository root inside a repository" do
        base = described_class.generation_base_dir({}, repo_mode: true)

        expect(base).to eq(File.join(Dir.pwd, "created_apps"))
      end
    end

    describe "class contents" do
      it "renders every supported Options skeleton" do
        expect(described_class.options_content("Demo", "standard (ElxApp::Options)"))
          .to include("Options = ElxApp::Options")
        expect(described_class.options_content("Demo", "custom subclass"))
          .to include("class Options < ElxApp::Options")
      end

      it "renders every supported Config skeleton" do
        expect(described_class.config_content("Demo", "standard (ElxApp::Config)"))
          .to include("Config = ElxApp::Config")
        expect(described_class.config_content("Demo", "custom subclass"))
          .to include("class Config < ElxApp::Config")
      end

      it "renders an application class wired to the module" do
        expect(described_class.app_content("Demo")).to include("class App < ElxApp::Application")
      end

      it "quotes the usage line in the generated executable" do
        content = described_class.exe_content("demo", "Demo", %(say "hi"))

        expect(content).to include(%(USAGE_LINE = "say \\"hi\\""))
        expect(content).to include(%(require_relative "../lib/demo/app"))
      end
    end
  end

  describe ElxApp::CreateAppConfigurator do
    it "offers the three application types with exe_lib by default" do
      allow(prompt).to receive(:select).with(
        "Application type:",
        ["single file application", "exe + lib folder application", "basic gem (using bundler)"],
        default: "exe + lib folder application"
      ).and_return("single file application")

      expect(described_class.new({}, repo_mode: true).ask_app_type).to eq("single_file")
    end

    it "preselects a supplied application type" do
      allow(prompt).to receive(:select).with(
        "Application type:",
        ["single file application", "exe + lib folder application", "basic gem (using bundler)"],
        default: "basic gem (using bundler)"
      ).and_return("basic gem (using bundler)")

      expect(described_class.new({}, repo_mode: true).ask_app_type(default: "gem")).to eq("gem")
    end

    it "uses git config values as gem author and email defaults" do
      success = instance_double(Process::Status, success?: true)
      allow(Open3).to receive(:capture2).with("git", "config", "--get", "user.name")
                                        .and_return(["Jane Doe\n", success])
      allow(Open3).to receive(:capture2).with("git", "config", "--get", "user.email")
                                        .and_return(["jane@example.com\n", success])
      configurator = described_class.new({}, repo_mode: true)

      expect(configurator.ask_gem_author).to eq("Jane Doe")
      expect(configurator.ask_gem_email).to eq("jane@example.com")
    end

    it "prompts for gem author and email when git config has no values" do
      configurator = described_class.new({}, repo_mode: true)

      expect(configurator.ask_gem_author).to eq("Test Author")
      expect(configurator.ask_gem_email).to eq("test@example.com")
    end

    it "uses git config user name as copyright holder for non-gem applications" do
      success = instance_double(Process::Status, success?: true)
      allow(Open3).to receive(:capture2).with("git", "config", "--get", "user.name")
                                        .and_return(["Jane Doe\n", success])
      config = { "app_name" => "demo", "usage_line" => "Demo", "app_type" => "exe_lib",
                 "options_kind" => "standard (ElxApp::Options)",
                 "config_kind" => "standard (ElxApp::Config)", "generic_groups" => [] }

      expect(prompt).not_to receive(:ask)
      described_class.new(config, repo_mode: true).configure_missing

      expect(config["copyright_holder"]).to eq("Jane Doe")
    end

    it "does not set a copyright holder for non-gem applications without a git user name" do
      config = { "app_name" => "demo", "usage_line" => "Demo", "app_type" => "single_file",
                 "options_kind" => "standard (ElxApp::Options)",
                 "config_kind" => "standard (ElxApp::Config)", "generic_groups" => [] }

      described_class.new(config, repo_mode: true).configure_missing

      expect(config["copyright_holder"]).to be_nil
    end

    it "asks for gem metadata when the gem application type is configured" do
      config = { "app_name" => "demo", "usage_line" => "Demo", "app_type" => "gem",
                 "options_kind" => "standard (ElxApp::Options)", "config_kind" => "standard (ElxApp::Config)",
                 "generic_groups" => [] }

      described_class.new(config, repo_mode: true).configure_missing

      expect(config).to include("gem_author" => "Test Author", "gem_email" => "test@example.com")
    end

    it "asks for gem metadata after selecting the gem type interactively" do
      config = {}
      allow(prompt).to receive(:select) do |message, *args|
        if message.to_s.match?(/Application type/)
          "basic gem (using bundler)"
        else
          choose_for(message, args)
        end
      end

      described_class.new(config, repo_mode: true).configure_missing

      expect(config).to include("app_type" => "gem", "gem_author" => "Test Author",
                                "gem_email" => "test@example.com")
    end

    it "offers only standard and custom Options classes" do
      expect(prompt).to receive(:select).with(
        "Options class type:", ["standard (ElxApp::Options)", "custom subclass"],
        default: "standard (ElxApp::Options)"
      )
      described_class.new({}, repo_mode: true).ask_options_kind
    end

    it "offers multiple groups with no preselection" do
      choices = {
        "output_level — Adapt output with --verbose / --quiet" => :output_level,
        "log — Write application logs" => :log,
        "config — Load application settings from YAML" => :config
      }
      allow(prompt).to receive(:multi_select)
        .with(/Generic option groups/, choices, default: []).and_return(%i[output_level config])

      configurator = described_class.new({}, repo_mode: true)
      expect(configurator.ask_generic_groups).to eq(%i[output_level config])
    end

    it "preserves an explicitly empty selection when configuring missing entries" do
      config = { "app_name" => "demo", "usage_line" => "Demo", "options_kind" => "custom subclass",
                 "config_kind" => "custom subclass", "generic_groups" => [] }
      expect(prompt).not_to receive(:multi_select)

      described_class.new(config, repo_mode: true).configure_missing
      expect(config["generic_groups"]).to eq([])
    end

    it "preselects existing generic groups by their menu positions" do
      allow(prompt).to receive(:multi_select).with(anything, anything,
                                                   default: [1, 3]).and_return(%i[output_level config])
      configurator = described_class.new({}, repo_mode: true)
      expect(configurator.ask_generic_groups(default: %i[config output_level])).to eq(%i[output_level config])
    end

    it "asks for the target path outside a repository" do
      configurator = described_class.new({}, repo_mode: false, default_target_path: nil)

      expect(configurator.vars_and_methods).to include("target_path" => :ask_target_path)
    end

    it "does not ask for the target path inside a repository" do
      configurator = described_class.new({}, repo_mode: true, default_target_path: nil)

      expect(configurator.vars_and_methods).not_to include("target_path")
    end

    it "keeps known values and only asks for the missing ones" do
      config = { "app_name" => "kept_app", "usage_line" => "Kept usage" }
      expect(prompt).to(receive(:ask).once { |m, *a, &b| answer_question(m, a, b) })
      expect(prompt).to(receive(:select).thrice { |m, *a| choose_for(m, a) })

      described_class.new(config, repo_mode: false, default_target_path: nil).configure_missing

      expect(config).to include("app_name" => "kept_app", "usage_line" => "Kept usage",
                                "app_type" => "exe_lib",
                                "options_kind" => "standard (ElxApp::Options)",
                                "config_kind" => "standard (ElxApp::Config)")
      expect(config["target_path"]).to eq(Dir.pwd)
    end

    it "asks again for blank values while keeping filled ones" do
      config = { "app_name" => "", "usage_line" => 42, "app_type" => "exe_lib",
                 "options_kind" => "custom subclass", "config_kind" => "custom subclass" }
      expect(prompt).to(receive(:ask).once { |m, *a, &b| answer_question(m, a, b) })
      expect(prompt).not_to receive(:select)

      described_class.new(config, repo_mode: true, default_target_path: nil).configure_missing

      expect(config).to include("app_name" => "prompted_app", "usage_line" => 42,
                                "app_type" => "exe_lib")
    end

    it "asks for every entry with #configure" do
      config = { "app_name" => "kept_app" }
      expect(prompt).to(receive(:ask).twice { |m, *a, &b| answer_question(m, a, b) })
      expect(prompt).to(receive(:select).thrice { |m, *a| choose_for(m, a) })

      described_class.new(config, repo_mode: true, default_target_path: nil).configure

      expect(config).to include("usage_line" => "Prompted usage line",
                                "app_type" => "exe_lib",
                                "options_kind" => "standard (ElxApp::Options)",
                                "config_kind" => "standard (ElxApp::Config)")
    end

    it "repeats the application name prompt until an answer is given" do
      allow(prompt).to receive(:ask).and_return("", "   ", "looped_app")
      configurator = described_class.new({}, repo_mode: true, default_target_path: nil)

      expect(configurator.ask_app_name).to eq("looped_app")
    end

    it "prefers the configured target path when one is given" do
      configurator = described_class.new({}, repo_mode: false, default_target_path: target_path)

      expect(configurator.ask_target_path).to eq(target_path)
    end
  end

  describe ElxApp::CreateAppMetadata do
    it "resolves explicit copyright settings before defaults" do
      expect(described_class.resolve_copyright({ "copyright" => true, "copyright_name" => "Jane Doe" },
                                               default_name: "Default")).to eq("Jane Doe")
      expect(described_class.resolve_copyright({ "copyright" => false, "copyright_name" => "Jane Doe" })).to be_nil
      expect(described_class.resolve_copyright({}, default_name: "Default")).to eq("Default")
    end

    it "treats the default copyright name as unresolved" do
      config = { "copyright" => true, "copyright_name" => described_class::DEFAULT_COPYRIGHT_NAME }

      expect(described_class.resolve_copyright(config, git_name: "Jane Doe")).to eq("Jane Doe")
      expect(described_class.resolve_copyright(config) { "Prompted" }).to eq("Prompted")
    end
  end

  describe ElxApp::Configurator do
    it "requires subclasses to declare the entries to prompt" do
      expect { described_class.new({}).vars_and_methods }
        .to raise_error(NotImplementedError, /Subclasses must implement/)
    end
  end
end
