require "rails_helper"

RSpec.describe Catalog::PhotoDecoder do
  def sample(format, size, border)
    image, error, status = Open3.capture3(described_class.command, "-size", size, "gradient:red-blue",
      "-bordercolor", "white", "-border", border, "#{format}:-", binmode: true)
    raise error unless status.success?

    image
  end

  it "decodes common formats and compensates for white borders and different resolutions" do
    original = described_class.call(sample("png", "100x120", "5"))
    expect(original.bytesize).to eq(770)
    expect(Catalog::PhotoDistance.between(original, original)).to eq(0)
    %w[jpeg webp].each do |format|
      other = described_class.call(sample(format, "200x240", "20"))
      expect(Catalog::PhotoDistance.between(original, other)).to be < Catalog::VisualMatch::REVIEW
    end
  end

  it "ignores invalid input, uniform placeholders and incomplete decoder output" do
    expect(described_class.call("<svg/>".b)).to be_nil
    expect(described_class.call("\xff\xd8\xff".b)).to be_nil
    blank = Open3.capture3(described_class.command, "-size", "40x40", "xc:white", "png:-", binmode: true).first
    expect(described_class.call(blank)).to be_nil
    allow(Open3).to receive(:capture3).and_return([ "32,32:bad", "", double(success?: true) ])
    expect(described_class.call(blank)).to be_nil
  end

  it "never invokes the Windows volume conversion utility" do
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with("CATALOG_IMAGE_TOOL").and_yield
    allow(Gem).to receive(:win_platform?).and_return(true)
    expect(described_class.command).to end_with("magick.exe")
    allow(Gem).to receive(:win_platform?).and_return(false)
    expect(described_class.command).to eq("convert")
  end
end
