# frozen_string_literal: true

require "spec_helper"

CFG_PATH = "spec/support/config"
CFG_MAIN = "main.yml"
CFG_ONE  = "loader_one.yml"
CFG_TWO  = "loader_two.yml"
CFG_FOO  = "foobar.yml"
CFG_BAD1 = "bad1.yml"
CFG_BAD2 = "bad2.yml"
CFG_BAD3 = "bad3.yml"
CFG_BAD4 = "bad4.yml"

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

  bad1_cfg = File.join(CFG_PATH, CFG_BAD1)
  File.write(bad1_cfg, <<~YML3)
    ---
    noloader: file:not-a-file.yml
    path: #{CFG_PATH}
    configfile: #{bad1_cfg}
  YML3

  bad2_cfg = File.join(CFG_PATH, CFG_BAD2)
  File.write(bad2_cfg, <<~YML4)
    ---
    nokey: file:#{CFG_ONE}
    path: #{CFG_PATH}
    configfile: #{bad2_cfg}
  YML4

  bad3_cfg = File.join(CFG_PATH, CFG_BAD3)
  File.write(bad3_cfg, <<~YML5)
    ---
    key: value
    other: [invalid: yaml: here]
  YML5

  bad4_cfg = File.join(CFG_PATH, CFG_BAD4)
  File.write(bad4_cfg, <<~YML5)
    ---
    - item one
    - item two
  YML5

  foobar_cfg = File.join(CFG_PATH, CFG_FOO)
  File.write(foobar_cfg, <<~YML6)
    ---
    foo:
      bar: baz
  YML6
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
  end

  after do
    FileUtils.rm_rf("#{cfg_path}/*")
  end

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
      expect(config.key?("foo.bar.baz")).to be true
    end

    it "test nested keys absence" do
      expect(config.key?("foo.box")).to be false
    end
  end

  describe "using `file:` loader" do
    it "has a list of loaders" do
      expect(cfg.loaders.any?).to be true
    end

    it "include config key from loaded file" do
      expect(cfg.get("level_1.loader_1.foo")).to eq "foo from loader_one"
    end

    it "raise LoaderFileNotFoundError when file not found" do
      bad1 = File.join(cfg_path, CFG_BAD1)
      expect { described_class.from_file(bad1) }.to raise_error(ElxApp::LoaderFileNotFoundError)
    end

    it "raise LoaderKeyNotFoundError when loader miss related key" do
      bad2 = File.join(cfg_path, CFG_BAD2)
      expect { described_class.from_file(bad2) }.to raise_error(ElxApp::LoaderKeyNotFoundError)
    end

    it "raise Error for invalid YAML in file" do
      bad3 = File.join(cfg_path, CFG_BAD3)
      expect { described_class.from_file(bad3) }.to raise_error(StandardError, /Failed to parse YAML file/)
    end

    it "raise Error when loaded YAML is not a Hash" do
      bad4 = File.join(cfg_path, CFG_BAD4)
      expect { described_class.from_file(bad4) }.to raise_error(StandardError, /Invalid YAML: must be a Hash/)
    end
  end
end
