# spec/path_utils_spec.rb
require "spec_helper"
require "tmpdir"

RSpec.describe ElxApp::PathUtils do
  let(:klass) do
    Class.new do
      include ElxApp::PathUtils
    end
  end
  let(:instance) { klass.new }

  describe "#ensure_writable_path" do
    it "creates a writable path" do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "test")
        expect(instance.ensure_writable_path(path)).to eq path
        expect(Dir.exist?(path)).to be true
      end
    end
  end
end
