require "rails_helper"
require "net/http"

RSpec.describe Retail::Discover do
  let(:url) { "https://www.rimi.lt/e-parduotuve/lt/produktai/duonos-gaminiai-/c/SH-3" }
  let(:client) { Retail::Client.new(Retail::Rimi) }
  let(:http) { Net::HTTP.new("www.rimi.lt") }
  let(:discovery) { described_class.new(Retail::Rimi) }
  let(:ok) { Net::HTTPOK.new("1.1", "200", "OK") }

  before do
    http
    allow(Net::HTTP).to receive(:new).and_return(http)
    allow_any_instance_of(Retail::Client).to receive(:sleep)
  end

  def pages(*names)
    allow(http).to receive(:get) do |_, _, &block|
      block.call(Rails.root.join("spec/fixtures/retail/#{names.shift}.html").binread)
      ok
    end
  end

  it "deduplicates across pages and reports limited trials" do
    pages(:page1, :page2, :page1)
    result = discovery.call(url)
    expect(result[:urls].size).to eq(2)
    expect(result[:complete]).to be(true)
    expect(discovery.call(url, limit: 1)[:complete]).to be(false)
  end

  it "stops on repeats, failed pages and oversized bodies" do
    pages(:page1, :page1)
    expect(discovery.call(url)[:complete]).to be(false)
    allow(http).to receive(:get).and_return(Net::HTTPNotFound.new("1.1", "404", "missing"))
    expect(discovery.call(url)).to eq(urls: [], complete: false)
    allow(http).to receive(:get).and_yield("x" * (4.megabytes + 1)).and_return(ok)
    expect { client.get(url) }.to raise_error(Retail::Client::Failure)
    allow(http).to receive(:get).and_raise(Net::ReadTimeout)
    expect { client.get(url) }.to raise_error(Retail::Client::Failure)
  end

  it "rechecks every redirect and refuses loops" do
    redirect = Net::HTTPFound.new("1.1", "302", "found")
    allow(http).to receive(:get).and_return(redirect)
    redirect["location"] = "https://elsewhere.test/"
    expect { client.get(url) }.to raise_error(Retail::Client::Failure)
    redirect["location"] = url
    expect { client.get(url) }.to raise_error(Retail::Client::Failure)
  end
end
