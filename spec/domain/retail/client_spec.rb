require "rails_helper"

RSpec.describe Retail::Client do
  let(:client) { described_class.new(Retail::Rimi) }

  it "distinguishes withdrawn products from transient failures and shop refusals" do
    { "404" => Net::HTTPNotFound, "410" => Net::HTTPGone }.each do |code, response|
      allow(client).to receive(:request).and_return([ response.new("1.1", code, "Missing"), "" ])
      expect { client.get(product_url) }.to raise_error(described_class::Missing)
    end
    allow(client).to receive(:request).and_return([ Net::HTTPServiceUnavailable.new("1.1", "503", "Busy"), "" ])
    expect { client.get(product_url) }.to raise_error(an_instance_of(described_class::Failure))
  end

  def connection
    socket = instance_double(Net::HTTP)
    started = false
    allow(socket).to receive(:started?) { started }
    allow(socket).to receive(:start) { started = true }
    allow(socket).to receive(:finish) { started = false }
    allow(socket).to receive(:get).and_yield("<p>food</p>").and_return(Net::HTTPOK.new("1.1", "200", "OK"))
    socket
  end

  it "reuses a connection across reads in a job and closes it even on failure" do
    socket = connection
    allow(client).to receive(:build_connection).and_return(socket)
    allow(client).to receive(:pace)
    expect do
      described_class.with_session do
        2.times { expect(client.get(product_url).text).to eq("food") }
        raise "interrupted"
      end
    end.to raise_error("interrupted")
    expect(client).to have_received(:build_connection).once
    expect(socket).to have_received(:start).once
    expect(socket).to have_received(:finish).once
  end

  it "allows the server to close the connection first" do
    socket = connection
    allow(client).to receive(:build_connection).and_return(socket)
    allow(client).to receive(:pace)
    described_class.with_session do
      client.get(product_url)
      allow(socket).to receive(:started?).and_return(false)
    end
    expect(socket).not_to have_received(:finish)
  end

  it "discards a failed connection before fetching another listing" do
    stale = connection
    allow(stale).to receive(:get).and_raise(EOFError)
    fresh = connection
    allow(client).to receive(:build_connection).and_return(stale, fresh)
    allow(client).to receive(:pace)
    described_class.with_session do
      expect { client.get(product_url) }.to raise_error(described_class::Failure)
      expect(client.get(product_url).text).to eq("food")
    end
    expect(stale).to have_received(:finish).once
    expect(fresh).to have_received(:finish).once
  end

  it "only waits out the remainder of each host's interval" do
    clock = 0.0
    allow(Process).to receive(:clock_gettime).and_call_original
    allow(Process).to receive(:clock_gettime).with(Process::CLOCK_MONOTONIC) { clock }
    allow(client).to receive(:sleep) { |duration| clock += duration }
    client.send(:pace, "one.test")
    clock += 0.75
    client.send(:pace, "two.test")
    client.send(:pace, "one.test")
    clock += 1.25
    client.send(:pace, "one.test")
    expect(client).to have_received(:sleep).once.with(0.25)
  end
end
