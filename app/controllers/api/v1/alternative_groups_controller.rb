# frozen_string_literal: true

class Api::V1::AlternativeGroupsController < Api::V1::CatalogController
  before_action :require_admin, except: :index
  rescue_from ActiveRecord::RecordNotUnique, with: :duplicate

  def index
    scope = AlternativeGroup.order(:name)
    scope = scope.joins(:alternatives).where(alternatives: { item_id: food_id(:item_id) }) if params.key?(:item_id)
    page = Paginate.for(scope: scope, page: params[:page], per_page: params[:per_page])
    respond({ groups: page[:records], pagination: page[:pagination] })
  end

  def show
    scope = group.alternatives.includes(:item).order(:id)
    page = Paginate.for(scope: scope, page: params[:page], per_page: params[:per_page])
    members = page[:records].map do |entry|
      { brand: entry.brand, review: entry.review, item: Items::Serialize.for(item: entry.item) }
    end
    respond({ members: members, pagination: page[:pagination] })
  end

  def create
    record = AlternativeGroup.create!(params.permit(:name, :unit))
    respond({ group: record }, status: :created)
  end

  def add
    entry = group.alternatives.create!(item: Item.active.find(food_id(:item_id)), brand: params.expect(:brand), review: params.expect(:review))
    respond({ alternative: entry }, status: :created)
  end

  def remove
    group.alternatives.find_by!(item_id: food_id(:item_id)).destroy!
    head :no_content
  end

  def destroy
    group.destroy!
    head :no_content
  end

  private

  def group
    AlternativeGroup.find(food_id(:id))
  end

  def duplicate
    render_validation_error(base: "Already exists")
  end
end
