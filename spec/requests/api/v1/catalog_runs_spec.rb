require "rails_helper"

RSpec.describe "Catalog operations" do
  let(:admin) { create(:user, admin: true) }
  let!(:store) { Store.find_or_create_by!(source: "rimi", area: "") }
  let(:path) { "/api/v1/catalog_runs" }
  let(:params) { { source: "rimi", operation: "refresh_prices" } }

  before { sign_in_as(admin) }

  it "previews by default, exposes progress and runs jobs in the background" do
    expect { post path, params: params, as: :json }.to have_enqueued_job(CatalogJob)
    expect(response).to have_http_status(:accepted)
    run = CatalogRun.find(json["runs"].first["id"])
    expect(run.dry_run?).to be(true)
    post path, params: params, as: :json
    expect(response).to have_http_status(:bad_request)
    CatalogJob.perform_now(run.id)
    get path
    expect(json["runs"].first).to include("state" => "completed", "source" => "rimi")
    get "#{path}/#{run.id}"
    expect(json["entries"]).to eq([])
  end

  it "paginates review outcomes and permits deliberate pause, resume and cancel" do
    post path, params: params.merge(dry_run: false), as: :json
    run = CatalogRun.find(json["runs"].first["id"])
    expect(run.dry_run?).to be(false)
    %w[created review failed].each do |outcome|
      run.entries.create!(external_id: outcome, outcome: outcome, payload: { name: "One", url: product_url })
    end
    get "#{path}/#{run.id}", params: { filter: "issues", per_page: 1 }
    expect(json["entries"].sole).to include("name" => "One", "outcome" => "review")
    expect(json["pagination"]["total_entries"]).to eq(2)
    post "#{path}/#{run.id}/pause"
    expect(json["run"]["state"]).to eq("paused")
    expect { post "#{path}/#{run.id}/resume" }.to have_enqueued_job(CatalogJob).with(run.id)
    expect(json["run"]["state"]).to eq("queued")
    post "#{path}/#{run.id}/pause"
    post "#{path}/#{run.id}/cancel"
    expect(json["run"]["state"]).to eq("cancelled")
  end

  it "only exposes candidate ids, labels and differing fields" do
    create(:item, name: "Duona 500 g", package_weight_grams: 500)
    create(:item, name: "Duona 0,5 kg", package_weight_grams: 500)
    get "#{path}/duplicates"
    expect(json["groups"].sole["items"].first.keys).to contain_exactly("id", "name")
  end

  it "rejects invalid sources, actions and string flags" do
    [ { source: "unknown" }, { operation: "destroy" }, { dry_run: "false" } ].each do |options|
      post path, params: params.merge(options), as: :json
      expect(response).to have_http_status(:bad_request)
    end
    expect(CatalogRun.count).to eq(0)
    get "#{path}/1a"
    expect(response).to have_http_status(:bad_request)
  end

  it "denies every read and action to regular users" do
    sign_in_as(create(:user))
    [ path, "#{path}/1", "#{path}/duplicates" ].each do |url|
      get url
      expect(response).to have_http_status(:forbidden)
    end
    [ path, "#{path}/1/pause", "#{path}/1/resume", "#{path}/1/cancel" ].each do |url|
      post url, params: params, as: :json
      expect(response).to have_http_status(:forbidden)
    end
  end
end
