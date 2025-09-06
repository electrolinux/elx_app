# frozen_string_literal: true

require "elx_app/text_files"

module ElxApp
  RSpec.describe "ElxApp::TextFiles module" do
    let(:demo) { TfDemo.new }
    let(:glob) { File.join(Dir.pwd, "**/*") }

    describe "#gather_files_from_patterns" do
      it "return an array of 'text' files from glob" do
        expect(demo.gather_files_from_patterns([glob])).to be_a(Array)
      end

      it "return an array of 'text' files from directory" do
        expect(demo.gather_files_from_patterns([Dir.pwd])).to be_a(Array)
      end

      it "create a hash of languages by files" do
        demo.gather_files_from_patterns([glob])
        expect(demo.files_language).to be_a(Hash)
      end

      it "raise NoTextFilesError when no matches found" do
        expect { demo.gather_files_from_patterns(["./*.nope"]) }.to raise_error(NoTextFilesError)
      end
    end
  end
end
