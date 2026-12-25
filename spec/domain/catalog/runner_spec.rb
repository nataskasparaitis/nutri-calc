require "rails_helper"

RSpec.describe Catalog::Runner do
  let(:store) { Store.find_or_create_by!(source: "rimi", area: "") }
  let(:admin) { create(:user, admin: true) }
  let(:batch) { CatalogRun.reserve!(store: store, user: admin, operation: "import") }
  let(:work) { double("Catalog operation") }
  let(:rows) { [ { external_id: "one" }, { external_id: "two" } ] }
  let(:runner) { described_class.new(batch, work) }

  before do
    allow(work).to receive(:discover).and_yield(rows).and_yield(rows)
    allow(work).to receive(:prepare).and_return(-> { "created" })
    allow(runner).to receive(:sleep)
  end

  it "serializes runs, deduplicates entries and records progress" do
    expect(batch.details).to include("total" => 0, "eta_seconds" => nil, "dry_run" => true)
    expect { CatalogRun.reserve!(store: store, user: admin, operation: "refresh_prices") }.to raise_error(CatalogRun::Conflict)
    runner.call
    expect(batch.details).to include("state" => "completed", "done" => 2, "eta_seconds" => 0)
    runner.call
    expect(work).to have_received(:prepare).twice
    expect { batch.pause! }.to raise_error(CatalogRun::Conflict)
    expect { batch.resume! }.to raise_error(CatalogRun::Conflict)
    expect { batch.cancel! }.to raise_error(CatalogRun::Conflict)
  end

  it "prevents a paused worker from publishing and resumes without replaying successes" do
    allow(work).to receive(:prepare).with(rows.last) do
      CatalogRun.find(batch.id).pause!
      -> { raise "late publication" }
    end
    runner.call
    expect(batch.reload.details).to include("state" => "paused", "done" => 1)
    batch.resume!
    allow(work).to receive(:prepare).with(rows.last).and_return(-> { "linked" })
    runner.call
    expect(batch.details["counts"]).to eq("created" => 1, "linked" => 1)
    expect(work).to have_received(:discover).once
  end

  it "skips withdrawn listings without sleeping or holding the store" do
    allow(work).to receive(:prepare).with(rows.first).and_raise(Retail::Client::Missing)
    runner.call
    expect(runner).not_to have_received(:sleep)
    expect(batch.reload.state).to eq("completed")
    expect(batch.details["counts"]).to eq("unavailable" => 1, "created" => 1)
  end

  it "retries transient errors and retains failures for a manual retry" do
    allow(work).to receive(:prepare).with(rows.last).and_raise(Retail::Client::Failure)
    runner.call
    expect(runner).to have_received(:sleep).twice
    expect(batch.reload.failure).to eq("incomplete")
    batch.resume!
    expect(batch.entries.pluck(:outcome)).to contain_exactly("created", "pending")
  end

  it "checkpoints a failed discovery and restarts it safely" do
    allow(work).to receive(:discover).and_raise(Retail::Client::Failure)
    runner.call
    expect(batch.reload.failure).to eq("discovery_failed")
    expect(batch.discovered).to be(false)
  end

  it "stops immediately on a retailer refusal" do
    allow(work).to receive(:prepare).and_raise(Retail::Client::Blocked)
    runner.call
    expect(runner).not_to have_received(:sleep)
    expect(batch.reload.failure).to eq("retailer_blocked")
  end

  it "rolls back a broken publication and can abandon paused work" do
    allow(work).to receive(:prepare).and_return(lambda {
      create(:item)
      raise "interrupted"
    })
    expect { expect { runner.call }.to raise_error("interrupted") }.not_to change(Item, :count)
    expect(batch.reload.details["done"]).to eq(0)
    batch.cancel!
    expect(batch.state).to eq("cancelled")
  end

  it "releases stale leases and rejects the previous worker" do
    token = batch.claim!
    batch.update_column(:updated_at, 11.minutes.ago)
    batch.resume!
    batch.claim!
    expect { batch.checkpoint!(token) { } }.to raise_error(CatalogRun::Interrupted)
  end

  it "rechecks permissions and handles removed owners" do
    batch.update!(user: nil)
    runner.call
    expect(batch.reload.failure).to eq("permission_changed")
    expect { CatalogRun.reserve!(store: store, user: create(:user), operation: "import") }.to raise_error(CatalogRun::Conflict)
  end

  it "preserves a concurrent pause during a failed request" do
    allow(work).to receive(:prepare) do
      CatalogRun.find(batch.id).pause!
      raise Retail::Client::Blocked
    end
    runner.call
    expect(batch.reload.failure).to be_nil
  end

  it "distinguishes a server refusal from a retryable failure" do
    client = Retail::Client.new(Retail::Rimi)
    allow(client).to receive(:request).and_return([ Net::HTTPTooManyRequests.new("1.1", "429", "Wait"), "" ])
    expect { client.get(product_url) }.to raise_error(Retail::Client::Blocked)
  end
end
