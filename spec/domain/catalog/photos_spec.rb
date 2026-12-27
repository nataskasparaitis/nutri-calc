require "rails_helper"
require "rake"

RSpec.describe Catalog::Photos do
  let(:url) { "https://cdn.barbora.lt/products/tin.png" }
  let(:cache) { described_class.new(write: true) }
  let(:fingerprint) { "f".b * 770 }

  it "accepts only HTTPS product paths on approved hosts" do
    expect(described_class.allowed?(url)).to be(true)
    [ nil, "https://user@cdn.barbora.lt/products/1.png", "http://cdn.barbora.lt/products/1.png",
      "https://cdn.barbora.lt:8080/products/x.png", "https://example.com/products/x.png",
      "https://cdn.barbora.lt/account", "#{url}?query", "#{url}#fragment", "#{url}/../file",
      "#{url}/%2e%2e" ].each do |unsafe|
      expect(described_class.allowed?(unsafe)).to be(false)
    end
    expect(cache.fetch(nil)).to be_nil
  end

  it "never follows a redirect for raw photo downloads" do
    redirect = Net::HTTPFound.new("1.1", "302", "Redirect")
    redirect["location"] = "#{url}2"
    client = Retail::Client.new(described_class)
    expect(client).to receive(:request).once.and_return([ redirect, "" ])
    expect { client.download(url) }.to raise_error(Retail::Client::Failure)
  end

  it "only persists successful fingerprints outside previews and reuses them by URL" do
    client = instance_double(Retail::Client)
    allow(Retail::Client).to receive(:new).and_return(client)
    expect(client).to receive(:download).twice.and_return("png")
    allow(Catalog::PhotoDecoder).to receive(:call).and_return(fingerprint)
    expect(described_class.new(write: false).fetch(url)).to eq(fingerprint)
    expect(CatalogPhoto.count).to eq(0)
    expect(cache.fetch(url)).to eq(fingerprint)
    expect(described_class.new(write: true).fetch(url)).to eq(fingerprint)
    expect(CatalogPhoto.sole.fingerprint).to eq(fingerprint)
  end

  it "skips broken images, retries on another run and stops requesting a refusing host" do
    allow_any_instance_of(Retail::Client).to receive(:download).and_return("bad")
    expect(cache.fetch(url)).to be_nil
    allow_any_instance_of(Retail::Client).to receive(:download).and_raise(Retail::Client::Missing)
    expect(cache.fetch(url)).to be_nil
    allow_any_instance_of(Retail::Client).to receive(:download).and_raise(Retail::Client::Blocked)
    expect(cache.fetch(url)).to be_nil
    expect(cache).to be_blocked
    expect_any_instance_of(Retail::Client).not_to receive(:download)
    expect(cache.fetch(url + "2")).to be_nil
    expect(CatalogPhoto.count).to be_zero
  end

  it "previews unique, supported live photos and skips already indexed URLs" do
    create(:item, image_url: url)
    create(:item, image_url: url)
    create(:item, :deleted, image_url: url + "retired")
    create(:item, image_url: url + "known")
    create(:item, image_url: nil)
    create(:item)
    CatalogPhoto.create!(url_key: CatalogPhoto.key(url + "known"), fingerprint: fingerprint)
    Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:index_photos")
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("APPLY").and_return(nil)
    expect { Rake::Task["catalog:index_photos"].execute }.to output(/"pending":1,"cached":1,"unsupported":1/).to_stdout
    expect_any_instance_of(described_class).to receive(:fetch).with(url).and_return(fingerprint)
    expect { Catalog::PhotoIndex.call(apply: true) }.to output(/"indexed":1,"failed":0/).to_stdout
  end

  it "leaves repeated failures pending for a restart" do
    allow_any_instance_of(Retail::Client).to receive(:download).and_raise(Retail::Client::Failure)
    worker = Catalog::PhotoWorker.new("cdn.barbora.lt", [ url ] * 9, instance_double(Catalog::PhotoProgress, record: nil))
    expect { worker.run }.to output(/"failed":8,"remaining":1/).to_stdout
  end
end
