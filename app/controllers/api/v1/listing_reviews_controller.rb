# frozen_string_literal: true

class Api::V1::ListingReviewsController < Api::V1::CatalogController
  before_action :require_admin

  def index
    scope = ImportRow.joins(:retail_import).where(retail_imports: { user: Current.user }, state: "preview")
    page = Paginate.for(scope: scope.order(:id), page: params[:page], per_page: params[:per_page])
    rows = page[:records].map { |row| row.details.merge(revision: ListingReview.for_row(row).pick(:id)) }
    respond({ rows: rows, pagination: page[:pagination] })
  end

  def create
    row = ImportRow.joins(:retail_import).where(retail_imports: { user: Current.user }, state: %w[preview published]).find(food_id(:row_id))
    decision = params.expect(:decision)
    item = Item.active.find(food_id(:item_id)) unless decision == "separate"
    review = Retail::Review.new(row, Current.user).record(decision, item, params[:revision])
    respond({ revision: review.id })
  rescue Retail::Identity::Conflict
    render_validation_error(item: "Product identity conflicts with the listing or a rejected match")
  rescue Retail::Review::Conflict
    render_validation_error(revision: "Reload the latest decision before changing it")
  end
end
