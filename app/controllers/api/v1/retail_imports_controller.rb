# frozen_string_literal: true

class Api::V1::RetailImportsController < Api::V1::CatalogController
  before_action :require_admin

  def index
    recent = RetailImport.where(user: Current.user).order(id: :desc).limit(10)
    respond({ imports: recent.as_json(only: %i[id state store_id url created_at]) })
  end

  def create
    batch = RetailImport.create!(user: Current.user, store: Store.find(food_id(:store_id)),
      url: params.expect(:url), max_products: params.fetch(:max_products, 5))
    enqueue(batch)
  end

  def show
    page = Paginate.for(scope: batch.import_rows.order(:id), page: params[:page], per_page: params[:per_page])
    respond({ import: batch.status, rows: review_rows(page[:records]), pagination: page[:pagination] })
  end

  def confirm
    rows = params.expect(rows: [ [ :id, :revision, :decision, :item_id, { corrections: Retail::Publish::FIELDS } ] ])
    raise ActionController::ParameterMissing, :rows if rows.size > 100

    results = rows.map do |input|
      id = input[:id].to_s
      row = batch.import_rows.find_by(id: id) if id.match?(/\A[1-9]\d{0,17}\z/)
      status = row ? Retail::Publish.new(row).call(input.to_h.symbolize_keys) : :failed
      { id: input[:id], status: status }
    end
    respond({ results: results, counts: results.pluck(:status).tally })
  end

  def retry_failed
    batch.with_lock do
      return render_validation_error(import: "still in progress") unless batch.retryable?

      batch.update!(state: "queued", updated_at: Time.current)
    end
    enqueue(batch)
  end

  private

  def review_rows(rows)
    store = batch.store
    ids = rows.map { |row| row.proposal.to_h["external_id"] }
    revisions = ListingReview.where(store: store, external_id: ids).group(:external_id).maximum(:id)
    current = StoreItem.where(store: store, external_id: ids).pluck(:external_id, :item_id).to_h
    rows.zip(ids).map do |row, key|
      row.details.merge(revision: revisions[key], linked_item_id: current[key])
    end
  end

  def batch
    @batch ||= RetailImport.where(user: Current.user).find(food_id(:id))
  end

  def enqueue(record)
    RetailPreviewJob.perform_later(record.id)
    respond({ import: record.status }, status: :accepted)
  end
end
