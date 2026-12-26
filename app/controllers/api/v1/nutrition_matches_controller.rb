# frozen_string_literal: true

class Api::V1::NutritionMatchesController < Api::V1::CatalogController
  before_action :require_admin

  def index
    scope = NutritionMatch.pending.preload(:item).order(:id)
    page = Paginate.for(scope: scope, page: params[:page], per_page: params[:per_page])
    matches = page[:records].map { |match| Catalog::MatchReview.new(match).details }
    respond({ matches: matches, pagination: page[:pagination] })
  end

  def update
    match = NutritionMatch.find(food_id(:id))
    Catalog::MatchReview.new(match).decide!(params.expect(:decision), Current.user)
    respond({ id: match.id, state: match.state })
  rescue Catalog::MatchReview::Changed
    render json: { code: Api::ResponseCodes::VALIDATION_ERROR, message: "This suggestion has changed. Reload the queue." },
      status: :conflict
  end
end
