# frozen_string_literal: true

class Users::Items::Ranked
  include Interactor::Initializer

  initialize_with_keyword_params :user, :frequent, :page, :per_page, :category

  def run
    usage = user.food_log_entries.where.not(item_id: nil).group(:item_id)
      .select("item_id, MAX(eaten_on) AS last_day, COUNT(*) AS uses_count")
    collection = Item.active.joins("INNER JOIN (#{usage.to_sql}) AS food_usage ON food_usage.item_id = items.id")
    scope = collection.in_category(category)
    scope = scope.order("food_usage.uses_count DESC") if frequent
    scope = scope.order("food_usage.last_day DESC", id: :desc)
    result = Paginate.for(scope: scope, page: page, per_page: per_page)

    {
      items: result[:records].map { |item| ::Items::Serialize.for(item: item) },
      has_other_foods: collection.in_category("other").exists?,
      pagination: result[:pagination]
    }
  end
end
