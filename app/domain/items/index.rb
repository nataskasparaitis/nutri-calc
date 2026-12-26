# frozen_string_literal: true

class Items::Index
  include Interactor::Initializer

  initialize_with_keyword_params :page, :per_page, :search, :category

  def run
    term = Sanitize::Text.for(search)
    scope = Item.active.in_category(category)
    scope = Items::Search.new(term).call(scope) if term.present?

    result = Paginate.for(
      scope: Items::Popularity.apply(scope).order(:name, :id),
      page: page,
      per_page: per_page
    )

    {
      items: result[:records].map { |item| Items::Serialize.with_favorites(item) },
      has_other_foods: Item.active.in_category("other").exists?,
      pagination: result[:pagination]
    }
  end
end
