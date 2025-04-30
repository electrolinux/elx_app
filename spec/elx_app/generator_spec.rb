# frozen_string_literal: true

require "tmpdir"

require "spec_helper"
# require "elx_app/generator"

RSpec.describe ElxApp::Generator do
  let(:tmpdir) { Dir.mktmpdir }
  let(:config) { ElxApp::Config.new({ "foo" => { "bar" => "baz" }, "path" => tmpdir, "configfile" => "test.yml" }) }
  let(:template_file) { File.join(tmpdir, "test.mustache") }

  before do
    File.write(template_file, "Hello, {{foo.bar}} from {{path}}")
  end

  after do
    FileUtils.rm_rf(tmpdir)
  end

  describe "#initialize" do
    it "raises ArgumentError for invalid config" do
      expect { described_class.new(template_file: template_file, config: nil) }
        .to raise_error(ArgumentError, /Config must be an ElxApp::Config instance/)
    end

    it "raises ArgumentError for missing template file" do
      expect { described_class.new(template_file: "", config: config) }
        .to raise_error(ArgumentError, /Template file must be specified/)
    end

    it "raises FileNotFoundError for non-existent template file" do
      expect { described_class.new(template_file: "/nonexistent.mustache", config: config) }
        .to raise_error(ElxApp::FileNotFoundError, /nonexistent.mustache/)
    end
  end

  describe "#render" do
    it "renders the template with config data" do
      generator = described_class.new(template_file: template_file, config: config)
      expect(generator.render).to eq "Hello, baz from #{tmpdir}"
    end
  end
end
