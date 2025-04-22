# frozen_string_literal: true

require "spec_helper"

CFG_PATH = "spec/support/config"
CFG_MAIN = "main.yml"
CFG_ONE  = "loader_one.yml"
CFG_TWO  = "loader_two.yml"

# rubocop:disable Metrics/MethodLength
def create_demo_config
  cfg_file = File.join(CFG_PATH, CFG_MAIN)
  File.write(cfg_file, <<~YML)
    ---
    level_1:
      loader_1: file:#{CFG_ONE}
      subkey:
        loader_2: file:#{CFG_TWO}
    path: #{CFG_PATH}
    configfile: #{cfg_file}
    foo:
      bar: baz
  YML

  cfg_one = File.join(CFG_PATH, CFG_ONE)
  File.write(cfg_one, <<~YML1)
    ---
    loader_1:
      foo: foo from loader_one
    path: #{CFG_PATH}
    configfile: #{cfg_one}
  YML1

  cfg_two = File.join(CFG_PATH, CFG_TWO)
  File.write(cfg_two, <<~YML2)
    ---
    loader_2:
      bar: bar from loader_two
    path: #{CFG_PATH}
    configfile: #{cfg_two}
  YML2
end
# rubocop:enable Metrics/MethodLength

RSpec.describe ElxApp::Config do
  let(:config) { described_class.new({ "foo" => { "bar" => { "baz" => "qux" } } }) }
  let(:cfg_path) { CFG_PATH }
  let(:cfg) { described_class.from_file(File.join(cfg_path, CFG_MAIN)) }

  before do
    FileUtils.mkdir_p(cfg_path)
    FileUtils.rm_rf("#{cfg_path}/*")
    create_demo_config
    # allow(ElxApp::Config).to receive(:configure_config_path).and_return(cfg_path)
  end

  # after do
  #   FileUtils.rm_rf(cfg_path)
  # end

  describe "#get" do
    it "retrieves nested keys" do
      expect(config.get("foo.bar.baz")).to eq "qux"
    end

    it "returns default for missing keys" do
      expect(config.get("missing", "default")).to eq "default"
    end

    context "when no default value given" do
      it "returns nil for missing keys" do
        expect(config.get("missing")).to be_nil
      end
    end

    context "when loaded from file" do
      it "has a path key" do
        expect(cfg.get("path")).to eq cfg_path
      end

      it "has a configfile key" do
        expect(cfg.get("configfile")).to eq File.join(cfg_path, CFG_MAIN)
      end
    end

    context "when contains loaders" do
      it "retrieves key from loader" do
        expect(cfg.get("level_1.loader_1")).to include("foo" => "foo from loader_one")
      end
    end
  end

  describe "#set" do
    it "sets nested keys" do
      config.set("foo.baz", "qux")
      expect(config.get("foo.baz")).to eq "qux"
    end

    context "when contains loaders" do
      it "set key for loader" do
        cfg.set("level_1.loader_1.demo", "set from spec file")
        expect(cfg.get("level_1.loader_1")).to include("demo" => "set from spec file")
      end
    end
  end

  describe "#key?" do
    it "test nested keys existence" do
      expect(config.key?("foo.bar.baz")).to eq true
    end

    it "test nested keys absence" do
      expect(config.key?("foo.box")).to eq false
    end
  end

  describe "using `file:` loader" do
    it "has a list of loaders" do
      expect(cfg.loaders.any?).to be true
    end

    it "include config key from loaded file" do
      expect(cfg.get("level_1.loader_1.foo")).to eq "foo from loader_one"
    end
  end
end
