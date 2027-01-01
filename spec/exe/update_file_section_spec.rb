# frozen_string_literal: true

require "fileutils"
require "spec_helper"
require "stringio"
require "tmpdir"
require "elx_app"

load File.join(__dir__, "../../exe/update_file_section")

RSpec.describe UpdateFileSection do
  let(:tmpdir) { Dir.mktmpdir("update_file_section_") }
  let(:target) { File.join(tmpdir, "target.conf") }
  let(:content_file) { File.join(tmpdir, "content.txt") }

  before do
    File.write(content_file, "alpha\nbeta\n")
  end

  after do
    FileUtils.rm_rf(tmpdir)
  end

  def start_app(*argv)
    described_class.new(options: described_class::Options.new).start(argv)
  end

  def capture_stdout
    original = $stdout
    $stdout = StringIO.new
    yield
    $stdout.string
  ensure
    $stdout = original
  end

  describe "#run" do
    it "creates the target file and appends a new section" do
      output = capture_stdout { start_app("-r", content_file, "-s", "DEMO", target) }

      expect(output).to include("Updated section 'DEMO' in '#{target}'")
      lines = File.read(target).lines.map(&:chomp)
      expect(lines.first).to match(/\A# created by \S+ on \d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\z/)
      expect(lines.drop(1)).to eq(["# BEGIN DEMO", "alpha", "beta", "# END DEMO"])
    end

    it "replaces the body of an existing section" do
      File.write(target, <<~CONF)
        # header
        # BEGIN DEMO
        old content
        # END DEMO
        # footer
      CONF

      capture_stdout { start_app("-r", content_file, "-s", "DEMO", target) }

      expect(File.read(target)).to eq(<<~CONF)
        # header
        # BEGIN DEMO
        alpha
        beta
        # END DEMO
        # footer
      CONF
    end

    it "supports a custom section prefix" do
      capture_stdout { start_app("-r", content_file, "-s", "DEMO", "--section-prefix", "//", target) }

      expect(File.read(target)).to include("// BEGIN DEMO\nalpha\nbeta\n// END DEMO")
    end

    it "reads the section body from stdin" do
      allow($stdin).to receive(:read_nonblock).with(1024 * 1024).and_return("from stdin\n")

      capture_stdout { start_app("-r", "-", "-s", "DEMO", target) }

      expect(File.read(target)).to include("# BEGIN DEMO\nfrom stdin\n# END DEMO")
    end

    it "falls back to an empty body when stdin is exhausted" do
      allow($stdin).to receive(:read_nonblock).with(1024 * 1024).and_raise(EOFError)

      capture_stdout { start_app("-r", "-", "-s", "DEMO", target) }

      expect(File.read(target)).to include("# BEGIN DEMO\n# END DEMO")
    end

    it "refuses a body that repeats the section markers" do
      markers = File.join(tmpdir, "markers.txt")
      File.write(markers, "# BEGIN DEMO\n")

      expect { start_app("-r", markers, "-s", "DEMO", target) }
        .to raise_error(ArgumentError, /Content cannot contain markers/)
    end

    it "rejects markers written in the wrong order" do
      File.write(target, "# END DEMO\n# BEGIN DEMO\n")

      expect { start_app("-r", content_file, "-s", "DEMO", target) }
        .to raise_error(ElxApp::Error, /Invalid markers/)
    end

    it "reports a target file that cannot be created" do
      app = described_class.new(options: described_class::Options.new)
      allow(app).to receive(:create)

      expect { app.start(["-r", content_file, "-s", "DEMO", target]) }
        .to raise_error(ElxApp::PathError, /No such file '#{target}'/)
    end
  end

  describe "option validation" do
    it "requires a content option" do
      expect do
        expect { start_app("-s", "DEMO", target) }.to raise_error(ElxApp::ExitError)
      end.to output(/ERROR: Need a content option/).to_stdout
    end

    it "requires a section name" do
      expect do
        expect { start_app("-r", content_file, target) }.to raise_error(ElxApp::ExitError)
      end.to output(/ERROR: Need a section-name option/).to_stdout
    end

    it "requires a file to update" do
      expect do
        expect { start_app("-r", content_file, "-s", "DEMO") }.to raise_error(ElxApp::ExitError)
      end.to output(/ERROR: Need a 'file_to_update' argument/).to_stdout
    end

    it "rejects unknown options" do
      status = nil
      expect do
        expect { start_app("-z") }.to raise_error(ElxApp::ExitError) { |error| status = error.status_code }
      end.to output(/invalid option/).to_stdout

      expect(status).to eq(1)
    end

    it "prints the usage for --help" do
      expect do
        expect { start_app("--help") }.to raise_error(ElxApp::ExitError)
      end.to output(/Usage: .*file_to_update/).to_stdout
    end
  end

  describe "the executable entry point" do
    it "starts the application from ARGV" do
      stub_const("ARGV", ["-r", content_file, "-s", "DEMO", target])

      output = capture_stdout { main }

      expect(output).to include("Updated section 'DEMO'")
      expect(File.read(target)).to include("# BEGIN DEMO")
    end

    it "exits with the status carried by an exit error" do
      stub_const("ARGV", ["-s", "DEMO"])
      status = nil

      expect do
        expect { main }.to raise_error(SystemExit) { |error| status = error.status }
      end.to output(/ERROR: Need a content option/).to_stdout

      expect(status).to eq(0)
    end

    it "exits with status 1 on unexpected errors" do
      stub_const("ARGV", ["-r", File.join(tmpdir, "absent.txt"), "-s", "DEMO", target])
      status = nil

      expect do
        expect { main }.to raise_error(SystemExit) { |error| status = error.status }
      end.to output(/absent\.txt/).to_stderr

      expect(status).to eq(1)
    end
  end
end
