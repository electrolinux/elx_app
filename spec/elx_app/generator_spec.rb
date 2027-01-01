# frozen_string_literal: true

require "tmpdir"

require "spec_helper"
require "elx_app/generator"

class Renderer
  attr_reader :config

  def initialize(config)
    config.set("foo.bar", "rendered")
    config.set("path", "inline renderer")
    @config = config
  end

  def before_render(event)
    # pp event; exit 0
    # event[:config] = @config
    event[:rendered] = "Hook from before_render event"
  end

  def after_render(event)
    event[:rendered] = "Decorated render: #{event[:rendered]}"
  end
end

RSpec.describe ElxApp::Generator do
  let(:tmpdir) { Dir.mktmpdir }
  let(:partials_dir) { File.join(tmpdir, "partials") }

  after do
    FileUtils.rm_rf(tmpdir)
  end

  describe "#initialize" do
    let(:config) { ElxApp::Config.new({ "foo" => { "bar" => "baz" }, "path" => tmpdir, "configfile" => "test.yml" }) }
    let(:template_file) { File.join(tmpdir, "test.mustache") }

    before do
      File.write(template_file, "Hello, {{foo.bar}} from {{path}}")
    end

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

    it "accepts partials_path parameter" do
      generator = described_class.new(template_file: template_file, config: config, partials_path: "/custom/partials")
      expect(generator.partials_path).to be_nil # path doesn't exist
    end

    it "sets partials_path when directory exists" do
      FileUtils.mkdir_p(partials_dir)
      generator = described_class.new(template_file: template_file, config: config, partials_path: partials_dir)
      expect(generator.partials_path).to eq(partials_dir)
    end

    it "auto-detects partials subfolder" do
      FileUtils.mkdir_p(partials_dir)
      generator = described_class.new(template_file: template_file, config: config)
      expect(generator.partials_path).to eq(partials_dir)
    end
  end

  describe "#render" do
    let(:config) { ElxApp::Config.new({ "foo" => { "bar" => "baz" }, "path" => tmpdir, "configfile" => "test.yml" }) }
    let(:template_file) { File.join(tmpdir, "test.mustache") }

    before do
      File.write(template_file, "Hello, {{foo.bar}} from {{path}}")
    end

    it "renders the template with config data" do
      generator = described_class.new(template_file: template_file, config: config)
      expect(generator.render).to eq "Hello, baz from #{tmpdir}"
    end

    context "when using successful events" do
      let(:renderer) { Renderer.new(config) }
      let(:ev_gen) { described_class.new(template_file: template_file, config: config) }

      before do
        ev_gen.subscribe(renderer)
      end

      it "render the template via :before_render event" do
        expect(ev_gen.render).to include("Hook from before_render event")
      end

      it "update the template via :after_render event" do
        expect(ev_gen.render).to include("Decorated render: ")
      end
    end
  end

  describe "partials functionality" do
    let(:template_with_partial) { File.join(tmpdir, "main.mustache") }
    let(:config_with_name) { ElxApp::Config.new({ "name" => "Test User", "title" => "Welcome" }) }

    before do
      FileUtils.mkdir_p(partials_dir)
      File.write(File.join(partials_dir, "header.mustache"), "Partial content: {{name}}")
      File.write(template_with_partial, "{{title}}\n{{>header}}")
    end

    context "with default partials directory" do
      it "renders template with partials from partials subfolder" do
        generator = described_class.new(template_file: template_with_partial, config: config_with_name)
        result = generator.render
        expect(result).to eq("Welcome\nPartial content: Test User")
      end
    end

    context "with custom partials path" do
      let(:custom_partials_dir) { File.join(tmpdir, "custom_partials") }
      let(:custom_partial_file) { File.join(custom_partials_dir, "header.mustache") }
      let(:custom_partial_content) { "Custom partial: {{name}}" }

      before do
        FileUtils.mkdir_p(custom_partials_dir)
        File.write(custom_partial_file, custom_partial_content)
      end

      it "renders template with partials from custom path" do
        generator = described_class.new(
          template_file: template_with_partial,
          config: config_with_name,
          partials_path: custom_partials_dir
        )
        result = generator.render
        expect(result).to eq("Welcome\nCustom partial: Test User")
      end
    end

    context "when partial file doesn't exist" do
      let(:template_with_missing_partial) { File.join(tmpdir, "missing.mustache") }

      before do
        File.write(template_with_missing_partial, "{{title}}\n{{>nonexistent}}")
      end

      it "falls back to default Mustache behavior" do
        generator = described_class.new(template_file: template_with_missing_partial, config: config_with_name)
        result = generator.render
        expect(result).to eq("Welcome\n")
      end
    end

    context "when no partials directory exists" do
      let(:clean_tmpdir) { Dir.mktmpdir }
      let(:template_without_partials_dir) { File.join(clean_tmpdir, "no_partials.mustache") }

      before do
        File.write(template_without_partials_dir, "{{title}}\n{{>header}}")
      end

      after do
        FileUtils.rm_rf(clean_tmpdir)
      end

      it "falls back to default Mustache behavior" do
        generator = described_class.new(template_file: template_without_partials_dir, config: config_with_name)
        result = generator.render
        expect(result).to eq("Welcome\n")
      end
    end
  end
end
