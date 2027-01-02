# frozen_string_literal: true

require "spec_helper"
require "fileutils"
require "tmpdir"
require "open3"
require "rbconfig"

load File.expand_path("../../exe/create_app", __dir__)

RSpec.describe ElxApp::CreateAppScaffold do
  let(:directory) { Dir.mktmpdir("generated_generics_") }
  let(:paths) { described_class.build_paths(directory, "demo") }
  let(:command) { [RbConfig.ruby, "-I", File.expand_path("../../lib", __dir__), paths[:exe_rb]] }

  after { FileUtils.rm_rf(directory) }

  def execute(*argv)
    stdout, stderr, status = Open3.capture3(*command, *argv)
    expect(status.success?).to be(true), stderr + stdout
    stdout
  end

  def generate(kind, groups)
    described_class.generate_files(paths, "Demo", "demo", {
                                     "options_kind" => kind, "generic_groups" => groups,
                                     "config_kind" => "custom subclass", "usage_line" => "Generated example"
                                   })
    define_custom_option if kind == "custom subclass"
  end

  def define_custom_option
    content = File.read(paths[:options_rb])
    updated = content.sub(
      /^      raise ElxApp::ExitError\.new\(1, "Define at least one option in:.*\)$/,
      '      parser.on("--custom-option TEXT", "Custom option") { |text| @custom_option = text }'
    )
    raise "custom options placeholder not found" if updated == content

    File.write(paths[:options_rb], updated)
  end

  %w[standard custom].each do |kind|
    (0..3).flat_map { |count| %i[output_level log config].combination(count).to_a }.each do |groups|
      context "with #{kind} options and #{groups.inspect}" do
        before { generate(kind == "custom" ? "custom subclass" : "standard (ElxApp::Options)", groups) }

        it "generates matching declarations and working selected behaviors" do
          expect(execute).to eq("Hello from Demo!\n")
          verify_contract(groups)
          verify_help(groups)
          verify_output if groups.include?(:output_level)
          verify_log if groups.include?(:log)
          verify_config(groups) if groups.include?(:config)
        end
      end
    end
  end

  def verify_contract(groups)
    probe = <<~RUBY
      require #{paths[:app_rb].dump}
      options = Demo::Options.new
      app = Demo::App.new(options: options)
      abort "Incompatible declarations" unless options.generic_groups == #{groups.inspect} && app.use_generics == #{groups.inspect}
    RUBY
    _, stderr, status = Open3.capture3(*command.take(3), "-e", probe)
    expect(status.success?).to be(true), stderr
  end

  def verify_help(groups)
    help = execute("--help")
    { output_level: %w[--verbose --quiet], log: %w[--log --log-file --log-level],
      config: %w[--config --config-file] }.each do |group, flags|
      flags.each do |flag|
        if groups.include?(group)
          expect(help).to include(flag)
        else
          expect(help).not_to include(flag)
        end
      end
    end
  end

  def verify_output
    expect(execute("--quiet")).to eq("")
    expect(execute("--verbose")).to eq("Hello from Demo!\nAdditional details from Demo.\n")
    stdout, stderr, status = Open3.capture3(*command, "--verbose", "--quiet")
    expect(status.success?).to be(false)
    expect(stdout + stderr).to include("Cannot combine --verbose and --quiet")
  end

  def verify_log
    log = File.join(directory, "example.log")
    expect(execute("--log-file", log, "--log-level", "INFO")).to eq("Hello from Demo!\n")
    expect(File.read(log)).to include("Hello from Demo!")
  end

  def verify_config(groups)
    config = File.join(directory, "example.yml")
    File.write(config, "message: Configured greeting\n")
    args = ["--config-file", config]
    log = File.join(directory, "configured.log")
    args += ["--log-file", log] if groups.include?(:log)
    args << "--quiet" if groups.include?(:output_level)

    expect(execute(*args)).to eq(groups.include?(:output_level) ? "" : "Configured greeting\n")
    expect(File.read(log)).to include("Configured greeting") if groups.include?(:log)
  end
end
