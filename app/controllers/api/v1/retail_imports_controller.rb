# frozen_string_literal: true

class Api::V1::RetailImportsController < Api::V1::CatalogController
  before_action :require_admin

  def create
    batch = RetailImport.create!(user: Current.user, store: Store.find(food_id(:store_id)),
      url: params.expect(:url), max_products: params.fetch(:max_products, 5))
    enqueue(batch)
  end

  def show
    page = Paginate.for(scope: batch.import_rows.order(:id), page: params[:page], per_page: params[:per_page])
    respond({ import: batch.status, rows: page[:records].map(&:details), pagination: page[:pagination] })
  end

  def retry_failed
    batch.with_lock do
      return render_validation_error(import: "still in progress") unless batch.state == "ready"

      batch.update!(state: "queued")
    end
    enqueue(batch)
  end

  private

  def batch
    @batch ||= RetailImport.where(user: Current.user).find(food_id(:id))
  end

  def enqueue(record)
    RetailPreviewJob.perform_later(record.id)
    respond({ import: record.status }, status: :accepted)
  end
end
