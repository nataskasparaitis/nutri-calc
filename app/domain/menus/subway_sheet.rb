# frozen_string_literal: true

require "open3"
require "tempfile"

class Menus::SubwaySheet
  GIT_READER = "C:/Program Files/Git/mingw64/bin/pdftotext.exe"
  HEADERS = [ "Lithuania", "Value Per Serving Size", "Value Per 100 Gram", "Serving Size", "Energy", "Salt" ].freeze
  SECTIONS = { "Sumuštiniai" => :sandwich, "Užkandžiai" => :side, "Sausainiai" => :cookie }.freeze
  Entry = Data.define(:name, :section, :weight, :nutrients)

  def self.read(pdf)
    raise "Missing Subway nutrition PDF" unless pdf.start_with?("%PDF-")

    Tempfile.create([ "subway", ".pdf" ], binmode: true) do |file|
      file.write(pdf)
      file.close
      # Git for Windows includes Xpdf. Poppler uses -layout for the same purpose.
      reader = File.file?(GIT_READER) ? [ GIT_READER, "-table" ] : [ "pdftotext", "-layout" ]
      text, _, status = Open3.capture3(*reader, "-enc", "UTF-8", file.path, "-", binmode: true)
      raise "Cannot read Subway nutrition PDF" unless status.success?

      new(text.force_encoding("UTF-8"))
    end
  end

  attr_reader :entries, :edition

  def initialize(text)
    heading = text.squish
    @edition = heading[/Subway Nutrition Information ([A-Za-z]+ \d{4})/, 1]
    raise "Unexpected Subway nutrition sheet" unless edition && HEADERS.all? { |header| heading.include?(header) }

    @entries = []
    section = nil
    text.each_line do |line|
      name = line.squish
      section = SECTIONS[name] if SECTIONS.key?(name) || [ "Kiekvienos dienos pasiūlymai", "Sauce" ].include?(name)
      parse(name, section) if section
    end
    raise "Missing Subway sandwich table" unless entries.any? { |item| item.section == :sandwich }
  end

  private

  def parse(line, section)
    # Ten serving columns followed by ten reference columns. Reject merged or shifted cells.
    match = line.match(/\A(.+?)((?: \d+(?:[.,]\d+)?){20})\z/)
    return unless match

    cells = match[2].tr(",", ".").split.map { |value| BigDecimal(value) }
    return unless cells[10] == 100 && cells[0].positive?
    return if (cells[2] - cells[12] * cells[0] / 100).abs > 3

    nutrients = { calories_per_portion: cells[2], fat_per_portion: cells[3], carbohydrate_per_portion: cells[5],
      protein_per_portion: cells[8], salt_per_portion: cells[9] }
    entries << Entry.new(match[1], section, cells[0], nutrients)
  end
end
