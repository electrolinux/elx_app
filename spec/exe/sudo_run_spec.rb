# frozen_string_literal: true

require "spec_helper"
require "open3"
require "tmpdir"
require "json"

RSpec.describe ElxApp::RootUtils do
  let(:script) { File.expand_path("../../bin/sudo_run.sh", __dir__) }

  it "reports missing arguments before invoking sudo" do
    _stdout, stderr, status = Open3.capture3("bash", script)

    expect(status.exitstatus).to eq(64)
    expect(stderr).to include("SCRIPT [ARGUMENTS...]")
  end

  it "reuses the local bundle and preserves arguments and stdin across a simulated sudo" do
    Dir.mktmpdir("sudo run ") do |directory|
      target = prepare_runtime_probe(directory)
      environment = { "PATH" => "#{directory}:#{ENV.fetch("PATH")}", "BUNDLE_PATH" => nil }
      stdout, stderr, status = Open3.capture3(
        environment, "bash", script, target, "Jean Dupont", "; echo unsafe", stdin_data: "hello\n"
      )

      expect(status.success?).to be(true), stderr
      expect(JSON.parse(stdout)).to eq(
        "argv" => ["Jean Dupont", "; echo unsafe"], "input" => "hello\n",
        "ruby" => RbConfig.ruby, "bundle" => Bundler.bundle_path.to_s
      )
    end
  end

  def prepare_runtime_probe(directory)
    # Strip sudo's -H and --, then execute the real env/Ruby/Bundler chain.
    sudo = File.join(directory, "sudo")
    File.write(sudo, "#!/bin/sh\nshift\nshift\nexec \"$@\"\n")
    File.chmod(0o755, sudo)
    target = File.join(directory, "test app.rb")
    File.write(target, <<~RUBY)
      require "elx_app"
      require "json"
      require "rbconfig"
      puts JSON.generate(argv: ARGV, input: STDIN.read, ruby: RbConfig.ruby, bundle: Bundler.bundle_path.to_s)
    RUBY
    target
  end
end
