# frozen_string_literal: true

require "elx_app"

RSpec.describe ElxApp::Display::TextFormatter do
  let(:display) { ElxApp::Display.new(level: :info) }

  describe "#text_format_title1" do
    it "formats a level-1 title with lines" do
      expect(display.text_format_title1("Title")).to match(/\A-+\nTitle\n-+\z/)
    end
  end

  describe "#text_format_list" do
    it "formats a list with bullets" do
      expect(display.text_format_list(%w[A B])).to eq("- A\n- B")
    end
  end

  describe "#text_format_table" do
    it "formats a table with headers" do
      rows = [%w[A B], %w[C D]]
      expected = "Col1 | Col2\n-----|-----\nA    | B\nC    | D"
      expect(display.text_format_table(rows, headers: %w[Col1 Col2])).to eq(expected)
    end
  end

  describe "#text_format_note" do
    it "formats a note with prefix" do
      expect(display.text_format_note("Test note")).to eq("Note: Test note")
    end
  end

  describe "#make_line" do
    it "creates a line with default length and character" do
      expect(display.send(:make_line)).to eq("-" * 79)
    end

    it "creates a line with custom length and character" do
      expect(display.send(:make_line, 5, "*")).to eq("*****")
    end
  end

  describe "#table_header_widths" do
    it "calculates maximum widths for headers and rows" do
      rows = [%w[aaa bb], %w[c dddd]]
      headers = %w[Col1 Col2]
      expect(display.send(:table_header_widths, rows, headers)).to eq([4, 4])
    end
  end
end
