# frozen_string_literal: true

require "tmpdir"

require "spec_helper"
require "elx_app/file_section_updater"

# FSU_FILE = "test.txt"

class BroadcastUpdater < ElxApp::FileSectionUpdater
  def before_update(_existing, new_content)
    new_content.unshift("#{prefix} before_update")
  end
end

# Tests for ElxApp::FileSectionUpdater
#
RSpec.describe ElxApp::FileSectionUpdater do
  let(:tmpdir) { Dir.mktmpdir }
  let(:file_path) { File.join(tmpdir, "test.txt") }
  let(:section) { "section" }
  let(:prefix) { "##" }
  let(:content) { %w[line1 line2] }
  let(:updater) do
    described_class.new(
      file_path: file_path,
      section: section,
      prefix: prefix,
      content: content
    )
  end

  after do
    FileUtils.rm_rf(tmpdir)
  end

  describe "#initialize" do
    it "raises ArgumentError for missing file path" do
      expect { described_class.new(file_path: nil, section: section) }
        .to raise_error(ArgumentError, /File path must be specified/)
    end

    it "raises ArgumentError for missing section" do
      expect { described_class.new(file_path: file_path, section: nil) }
        .to raise_error(ArgumentError, /Section must be specified/)
    end

    it "raises ArgumentError for missing prefix" do
      expect { described_class.new(file_path: file_path, section: section, prefix: nil) }
        .to raise_error(ArgumentError, /Prefix must be specified/)
    end
  end

  # --------------------------------------

  describe "#update" do
    context "when file does not exist" do
      it "creates file with markers and content" do
        updater.update
        expect(File.read(file_path)).to eq "## BEGIN section\nline1\nline2\n## END section\n"
      end
    end

    context "when file exists with markers" do
      before do
        File.write(file_path, <<~DEMO)
          header
          ## BEGIN section
          old content
          ## END section
          footer
        DEMO
      end

      it "replaces content between markers" do
        updater.update
        expect(File.read(file_path)).to eq "header\n## BEGIN section\nline1\nline2\n## END section\nfooter\n"
      end
    end

    context "when file exists without markers" do
      before do
        File.write(file_path, "header\ncontent\nfooter\n")
      end

      it "appends markers and content" do
        updater.update
        expect(File.read(file_path)).to eq "header\ncontent\nfooter\n## BEGIN section\nline1\nline2\n## END section\n"
      end
    end

    context "when markers are invalid" do
      before do
        File.write(file_path, "## END section\n## BEGIN section\n")
      end

      it "raises Error for invalid marker order" do
        expect { updater.update }.to raise_error(ElxApp::Error, /Invalid markers/)
      end
    end
  end

  # --------------------------------------

  describe "#update via broadcasted event" do
    let(:broadcasted) do
      BroadcastUpdater.new(
        file_path: file_path,
        section: section,
        prefix: prefix,
        content: content
      )
    end

    before do
      broadcasted.subscribe(broadcasted)
    end

    context "when file exists with markers" do
      before do
        File.write(file_path, <<~TXT)
          header
          ## BEGIN section
          old content
          ## END section
          footer
        TXT
      end

      it "replaces content between markers" do
        broadcasted.update
        text = "header\n## BEGIN section\n## before_update\nline1\nline2\n## END section\nfooter\n"
        expect(File.read(file_path)).to eq text
      end
    end

    context "when file exists without markers" do
      before do
        File.write(file_path, "header\ncontent\nfooter\n")
      end

      it "appends markers and content" do
        broadcasted.update
        expect(File.read(file_path)).to eq "header\ncontent\nfooter\n## BEGIN section\nline1\nline2\n## END section\n"
      end
    end

    context "when markers are invalid" do
      before do
        File.write(file_path, "## END section\n## BEGIN section\n")
      end

      it "raises Error for invalid marker order" do
        expect { broadcasted.update }.to raise_error(ElxApp::Error, /Invalid markers/)
      end
    end
  end
end
