require "rails_helper"

RSpec.describe "Catalog photo indexing" do
  let(:admin) { create(:user, admin: true) }
  let(:path) { "/api/v1/catalog_runs" }
  let(:retry_path) { "#{path}/retry_photos" }
  let(:url) { "https://cdn.barbora.lt/products/tin.png" }
  let(:image) { "f".b * 770 }
  let(:host) { "cdn.barbora.lt" }

  before { sign_in_as(admin) }

  def index
    expect { Catalog::PhotoIndex.call(apply: true) }.to output(/pending/).to_stdout
  end

  def status
    get path
    json.fetch("photo_index")
  end

  def retry_job
    expect { post retry_path, as: :json }.to have_enqueued_job(PhotoIndexRetryJob)
    expect(response).to have_http_status(:accepted)
    expect(json["photo_index"]).to include("state" => "queued", "retrying" => true)
    [ PhotoIndexRun.current.lease, admin.id ]
  end

  it "exposes no URLs, keys or tokens and retries only failed, still-active photos" do
    expect(status).to be_nil
    post retry_path
    expect(response).to have_http_status(:bad_request)
    create(:item, image_url: url)
    create(:item, image_url: url)
    create(:item, image_url: url + "good")
    create(:item, image_url: url + "recovered")
    retired = create(:item, image_url: url + "retired")
    replaced = create(:item, image_url: url + "old")
    create(:item, image_url: "https://other.example/photo")
    allow(Catalog::PhotoDecoder).to receive(:call).and_return(nil)
    allow(Catalog::PhotoDecoder).to receive(:call).with(url + "good").and_return(image)
    allow_any_instance_of(Retail::Client).to receive(:download) { |_, address| address }
    index
    expect(status).to include("state" => "completed", "unsupported" => 1,
      "stores" => [ { "source" => "barbora", "total" => 5, "indexed" => 1, "failed" => 4, "blocked" => false } ])
    expect(response.body).not_to include(url, CatalogPhoto.key(url), "lease")
    job = retry_job
    expect { post retry_path }.not_to have_enqueued_job(PhotoIndexRetryJob)
    expect(response).to have_http_status(:bad_request)
    expect { Catalog::PhotoIndex.call(apply: true) }.to raise_error(PhotoIndexRun::Busy)

    retired.update!(deleted_at: Time.current)
    replaced.update!(image_url: url + "new")
    CatalogPhoto.create!(url_key: CatalogPhoto.key(url + "recovered"), fingerprint: image)
    expect_any_instance_of(Retail::Client).to receive(:download).once.with(url).and_return("fixed")
    allow(Catalog::PhotoDecoder).to receive(:call).with("fixed").and_return(image)
    expect { PhotoIndexRetryJob.perform_now(*job) }.to change(CatalogPhoto, :count).by(1)
    expect(status["stores"].sole).to include("indexed" => 3, "total" => 3, "failed" => 0, "retried" => 4)
    expect(PhotoIndexFailure.count).to be_zero
    expect { PhotoIndexRetryJob.perform_now(*job) }.not_to change(CatalogPhoto, :count)
    post retry_path
    expect(response).to have_http_status(:bad_request)
  end

  it "leaves unattempted photos pending on a refusal and keeps failed retries eligible" do
    3.times { |i| create(:item, image_url: url + i.to_s) }
    allow_any_instance_of(Retail::Client).to receive(:download).and_raise(Retail::Client::Blocked)
    index
    expect(status["stores"].sole).to include("blocked" => true, "failed" => 1, "total" => 3)
    job = retry_job
    expect { PhotoIndexRetryJob.perform_now(*job) }.not_to change(PhotoIndexFailure, :count)
    expect(status["stores"].sole).to include("failed" => 1, "retried" => 1, "retry_total" => 1)
    job = retry_job
    admin.update!(admin: false)
    expect_any_instance_of(Retail::Client).not_to receive(:download)
    PhotoIndexRetryJob.perform_now(*job)
    expect(PhotoIndexRun.current.state).to eq("interrupted")
  end

  it "reports the slowest active source and lets a new worker reclaim an abandoned lease" do
    row = { total: 130, indexed: 30, cached: 10, failed: 0, started: 20.seconds.ago.to_i }
    token = PhotoIndexRun.start!({ barbora: row, rimi: row.merge(total: 30), iki: row.merge(blocked: true) }, 0)
    expect(status["eta_seconds"]).to be_between(105, 115)
    run = PhotoIndexRun.current
    run.update!(updated_at: 11.minutes.ago)
    expect(status["state"]).to eq("interrupted")
    PhotoIndexRun.start!({ barbora: row.merge(retried: 10, retry_total: 20) }, 0)
    expect { run.finish!(token, "completed") }.to raise_error(PhotoIndexRun::Replaced)
    run.reload.update!(retrying: true)
    expect(status["eta_seconds"]).to be_between(22, 25)
    run.stores["barbora"]["retried"] = 1
    run.save!
    expect(status["eta_seconds"]).to be_nil
  end

  it "reports an interrupted run on an unexpected worker error" do
    token = PhotoIndexRun.start!({}, 0)
    allow(Catalog::PhotoIndex).to receive(:work).and_raise("interrupted")
    expect { Catalog::PhotoIndex.process({ host => [ url ] }, token) }.to raise_error("interrupted")
    expect(status["state"]).to eq("interrupted")
  end

  it "requires admin permissions for retry" do
    sign_in_as(create(:user))
    post retry_path
    expect(response).to have_http_status(:forbidden)
  end
end
