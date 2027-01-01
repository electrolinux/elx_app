# frozen_string_literal: true

require "fileutils"
require "tmpdir"
require "spec_helper"

def create_demo_config(path, demo)
  create_main_config(path, demo)
  create_config_one(path, demo)
  create_config_two(path, demo)
  create_config_bad1(path, demo)
  create_config_bad2(path, demo)
  create_config_bad3(path, demo)
  create_config_bad4(path, demo)
  create_config_nokey(path)
  create_config_foobar(path)
  create_builder_files(path, demo)
  create_read_file(path, demo)
  system("touch #{File.join(path, demo["test"])}")
end

def create_main_config(path, demo)
  cfg_file = File.join(path, demo["main"])
  File.write(cfg_file, <<~YML)
    ---
    level_1:
      loader_1: file:#{demo["one"]}
      subkey:
        loader_2: file:#{demo["two"]}
    path: #{path}
    configfile: #{cfg_file}
    foo:
      bar: baz
    world: there
    vars_key: vars:Hello {world}
    reader_key: readfile:#{File.join(path, "read.txt")}
    builder_key: builder:build_*.yml
  YML
end

def create_config_one(path, demo)
  cfg_one = File.join(path, demo["one"])
  File.write(cfg_one, <<~YML)
    ---
    loader_1:
      foo: foo from loader_one
    path: #{path}
    configfile: #{cfg_one}
  YML
end

def create_config_two(path, demo)
  cfg_two = File.join(path, demo["two"])
  File.write(cfg_two, <<~YML)
    ---
    loader_2:
      bar: bar from loader_two
    path: #{path}
    configfile: #{cfg_two}
  YML
end

def create_config_bad1(path, demo)
  bad1_cfg = File.join(path, demo["bad1"])
  File.write(bad1_cfg, <<~YML)
    ---
    noloader: file:not-a-file.yml
    path: #{path}
    configfile: #{bad1_cfg}
  YML
end

def create_config_bad2(path, demo)
  bad2_cfg = File.join(path, demo["bad2"])
  File.write(bad2_cfg, <<~YML)
    ---
    nokey: file:nokey.yml
    path: #{path}
    configfile: #{bad2_cfg}
  YML
end

def create_config_bad3(path, demo)
  bad3_cfg = File.join(path, demo["bad3"])
  File.write(bad3_cfg, <<~YML)
    ---
    key: value
    other: [invalid: yaml: here]
  YML
end

def create_config_bad4(path, demo)
  bad4_cfg = File.join(path, demo["bad4"])
  File.write(bad4_cfg, <<~YML)
    ---
    - item one
    - item two
  YML
end

def create_config_nokey(path)
  nokey_cfg = File.join(path, "nokey.yml")
  File.write(nokey_cfg, <<~YML)
    ---
    path: #{path}
    configfile: #{nokey_cfg}
  YML
end

def create_config_foobar(path)
  foobar_cfg = File.join(path, "foo")
  File.write(foobar_cfg, <<~YML)
    ---
    foo:
      bar: baz
  YML
end

def create_builder_files(path, _demo)
  a_cfg = File.join(path, "build_a.yml")
  File.write(a_cfg, <<~YML)
    ---
    foo: from a
  YML
  b_cfg = File.join(path, "build_b.yml")
  File.write(b_cfg, <<~YML)
    ---
    bar: from b
  YML
end

def create_read_file(path, _demo)
  read_file = File.join(path, "read.txt")
  File.write(read_file, "read content")
end

RSpec.describe ElxApp::Config do
  let(:demo) do
    {
      "main" => "main.yml",
      "one" => "loader_one.yml",
      "two" => "loader_two.yml",
      "foo" => "foobar.yml",
      "bad1" => "bad1.yml",
      "bad2" => "bad2.yml",
      "bad3" => "bad3.yml",
      "bad4" => "bad4.yml",
      "test" => "config_test.yml"
    }
  end
  let(:config) { described_class.new({ "foo" => { "bar" => { "baz" => "qux" } } }) }
  let(:cfg_path) { Dir.mktmpdir }
  let(:cfg) { described_class.from_file(File.join(cfg_path, demo["main"])) }

  before do
    create_demo_config(cfg_path, demo)
  end

  after do
    FileUtils.rm_rf(cfg_path)
  end

  describe "#get" do
    it "retrieves nested keys" do
      expect(config.get("foo.bar.baz")).to eq "qux"
    end

    it "returns default for missing keys" do
      expect(config.get("missing", "default")).to eq "default"
    end

    it "preserves false and nil values for existing keys" do
      config = described_class.new({ "disabled" => false, "empty" => nil })

      expect(config.get("disabled", true)).to be false
      expect(config.get("empty", "default")).to be_nil
    end

    it "accepts symbol keys when plugins are registered" do
      config = described_class.new({ "name" => "Ruby", "message" => "vars:Hello {name}" })

      expect(config.get(:message)).to eq "Hello Ruby"
    end

    it "rejects malformed keys" do
      expect { config.get("foo..bar") }.to raise_error(ElxApp::InvalidKeyError)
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
        expect(cfg.get("configfile")).to eq File.join(cfg_path, demo["main"])
      end
    end

    context "when contains loaders" do
      it "retrieves key from loader" do
        expect(cfg.get("level_1.loader_1")).to include("foo" => "foo from loader_one")
      end
    end
  end

  describe "configuration file intent" do
    it "requires an existing file when loading" do
      missing = File.join(cfg_path, "missing.yml")

      expect { described_class.from_file(missing) }
        .to raise_error(ElxApp::ConfigFileNotFoundError)
    end

    it "prepares a new file only through the explicit creation API" do
      filename = File.join(cfg_path, "new.yml")

      created = described_class.create_for_file(filename)

      expect(created.get("configfile")).to eq(filename)
      expect(File.exist?(filename)).to be false
    end
  end

  describe "defaults" do
    it "deeply merges nested application defaults" do
      config_class = Class.new(described_class) do
        def default_settings
          { "server" => { "host" => "localhost", "port" => 80 } }
        end
      end

      merged = config_class.new({ "server" => { "port" => 8080 } })

      expect(merged.get("server")).to eq({ "host" => "localhost", "port" => 8080 })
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

  describe "#delete" do
    it "deletes nested keys" do
      config.delete("foo.bar")
      expect(config.key?("foo.bar")).to be false
    end

    it "deletes plain keys" do
      config.delete("foo")
      expect(config.key?("foo")).to be false
      expect(config.raw_settings).not_to have_key("foo")
    end

    it "refuses to delete a key referenced by a vars loader" do
      expect { cfg.delete("world") }
        .to raise_error(ElxApp::Error, /referenced by 'vars_key'/)
    end

    context "when deleting a loader sub-key" do
      it "persists the deletion into the loader source and keeps the loader association" do
        cfg.delete("level_1.loader_1.foo")

        expect(cfg.key?("level_1.loader_1.foo")).to be false
        expect(cfg.plugins).to include("level_1.loader_1")

        reloaded = described_class.from_file(File.join(cfg_path, demo["main"]))
        expect(reloaded.key?("level_1.loader_1.foo")).to be false
        expect(reloaded.get("level_1.loader_1")).to eq({})
      end
    end

    context "when deleting a whole loader key" do
      it "removes the association and the raw reference, but keeps the loader file" do
        cfg.delete("level_1.loader_1")
        cfg.write

        reloaded = described_class.from_file(File.join(cfg_path, demo["main"]))
        expect(reloaded.key?("level_1.loader_1")).to be false
        expect(File.read(File.join(cfg_path, demo["main"]))).not_to include("file:#{demo["one"]}")
        expect(File.exist?(File.join(cfg_path, demo["one"]))).to be true
      end
    end

    context "when deleting through a read-only plugin" do
      it "refuses to delete a reader sub-key" do
        expect { cfg.delete("reader_key.leaf") }
          .to raise_error(ElxApp::Error, /read-only/)
      end

      it "refuses to delete a builder sub-key" do
        expect { cfg.delete("builder_key.foo") }
          .to raise_error(ElxApp::Error, /read-only/)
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

    context "when accessing a nested key in a non-container value" do
      let(:settings) { { "foo" => "bar" } }
      let(:config) { described_class.new(settings) }

      it "returns false for a key in a non-container type" do
        expect(config.key?("foo.bar")).to be false
      end
    end
  end

  describe "using `file:` plugin" do
    it "has a list of loaders" do
      expect(cfg.loaders.any?).to be true
    end

    it "include config key from loaded file" do
      expect(cfg.get("level_1.loader_1.foo")).to eq "foo from loader_one"
    end

    it "raise LoaderFileNotFoundError when file not found" do
      bad1 = File.join(cfg_path, demo["bad1"])
      expect { described_class.from_file(bad1) }.to raise_error(ElxApp::FileLoaderPlugin::LoaderFileNotFoundError)
    end

    it "raise LoaderKeyNotFoundError when loader miss related key" do
      bad2 = File.join(cfg_path, demo["bad2"])
      expect { described_class.from_file(bad2) }.to raise_error(ElxApp::FileLoaderPlugin::LoaderKeyNotFoundError)
    end

    it "raise Error for invalid YAML in file" do
      bad3 = File.join(cfg_path, demo["bad3"])
      expect { described_class.from_file(bad3) }.to raise_error(ElxApp::ConfigParseError, /Failed to parse YAML file/)
    end

    it "raise Error when loaded YAML is not a Hash" do
      bad4 = File.join(cfg_path, demo["bad4"])
      expect { described_class.from_file(bad4) }
        .to raise_error(ElxApp::ConfigParseError, /Invalid YAML: must be a Hash/)
    end
  end

  describe "#write" do
    it "writes settings to configfile" do
      config_file = File.join(cfg_path, "config_test.yml")
      config = described_class.new({ "foo" => "bar", "configfile" => config_file, "path" => cfg_path })
      config.write
      expect(YAML.load_file(config_file)).to eq({ "foo" => "bar", "configfile" => config_file, "path" => cfg_path })
    end

    it "raises error for unwritable configfile" do
      config = described_class.new({ "foo" => "bar", "configfile" => "/root/test.yml" })
      expect { config.write }.to raise_error(ElxApp::Error, /Config is missing a valid \(writable\) 'configfile' entry/)
    end

    context "when configfile is not writable" do
      let(:settings) { { "configfile" => "/unwritable/file.yml" } }
      let(:config) { described_class.new(settings) }

      it "raises an error for unwritable config file" do
        # Default mock for File.writable? to avoid unexpected errors
        allow(File).to receive(:writable?).and_return(true)
        # Specific mock for our file
        allow(File).to receive(:writable?).with("/unwritable/file.yml").and_return(false)
        allow(File).to receive(:writable?).with("/unwritable").and_return(false)

        expect { config.write }
          .to raise_error(ElxApp::Error, "Config is missing a valid (writable) 'configfile' entry.")
      end

      it "raises an error when writing fails with Errno::EACCES" do
        # Default mock for File.writable?
        allow(File).to receive(:writable?).and_return(true)
        # Specific mock for our file
        allow(File).to receive(:writable?).with("/unwritable/file.yml").and_return(true)
        # Mock File.write to raise an error
        allow(File).to receive(:write).with("/unwritable/file.yml", any_args).and_raise(Errno::EACCES,
                                                                                        "Permission denied")

        expect { config.write }
          .to raise_error(ElxApp::FileNotWritableError, /Cannot write to config file .*Permission denied/)
      end
    end

    context "when the config contains loaders" do
      it "persists settings mutations of a loader into the loader source" do
        cfg.settings.dig("level_1", "loader_1").delete("foo")
        cfg.settings.dig("level_1", "loader_1")["mutated"] = "in memory"

        cfg.write

        reloaded = described_class.from_file(File.join(cfg_path, demo["main"]))
        expect(reloaded.get("level_1.loader_1.mutated")).to eq "in memory"
        expect(reloaded.key?("level_1.loader_1.foo")).to be false
      end

      it "keeps raw plugin references in the main configfile" do
        cfg.write

        content = File.read(File.join(cfg_path, demo["main"]))
        expect(content).to include("loader_1: file:#{demo["one"]}")
        expect(content).not_to include("foo from loader_one")
      end

      it "does not flush read-only plugins such as readers, builders and vars" do
        expect { cfg.write }.not_to raise_error
      end
    end
  end

  describe "#writable_configfile?" do
    it "returns false if configfile is missing" do
      config = described_class.new({})
      expect(config.send(:writable_configfile?)).to be false
    end

    it "returns false for unwritable file" do
      config_file = File.join(cfg_path, "config_test.yml")
      File.write(config_file, "---\nfoo: bar")
      File.chmod(0o400, config_file)
      config = described_class.new({ "configfile" => config_file })
      expect(config.send(:writable_configfile?)).to be false
    end
  end

  describe ".load_yaml_file" do
    context "when YAML file does not return a Hash" do
      let(:filename) { "invalid.yml" }

      it "raises an error for non-Hash YAML content" do
        allow(YAML).to receive(:load_file).with(filename).and_return(["not a hash"])
        expect { described_class.load_yaml_file(filename) }
          .to raise_error(ElxApp::ConfigParseError, "Invalid YAML: must be a Hash")
      end
    end
  end

  describe "integration with plugins" do
    describe "vars: plugin" do
      it "interpolates variables correctly" do
        expect(cfg.get("vars_key")).to eq "Hello there"
      end

      it "keeps the persisted plugin reference canonical" do
        expect(cfg.to_raw_h["vars_key"]).to eq "vars:Hello {world}"
        expect(cfg.to_h["vars_key"]).to eq "Hello there"
      end
    end

    describe "readfile: plugin" do
      it "reads file content correctly" do
        expect(cfg.get("reader_key")).to eq "read content"
      end
    end

    describe "builder: plugin" do
      it "builds config from glob correctly" do
        expect(cfg.get("builder_key.build_a.foo")).to eq "from a"
        expect(cfg.get("builder_key.build_b.bar")).to eq "from b"
      end
    end
  end
end
