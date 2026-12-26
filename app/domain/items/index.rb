# frozen_string_literal: true

class Items::Index
  include Interactor::Initializer

  initialize_with_keyword_params :page, :per_page, :search, :category

  def run
    term = Sanitize::Text.for(search)
    scope = term.present? ? Items::Search.new(term).call : Item.active

    result = Paginate.for(
      scope: scope.in_category(category).order(:name, :id),
      page: page,
      per_page: per_page
    )

    {
      items: result[:records].map { |item| Items::Serialize.for(item: item) },
      has_other_foods: Item.active.in_category("other").exists?,
      pagination: result[:pagination]
    }
  end
end
