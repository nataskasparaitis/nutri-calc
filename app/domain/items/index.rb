# frozen_string_literal: true

class Items::Index
  include Interactor::Initializer

  initialize_with_keyword_params :page, :per_page, :search

  def run
    scope = Item.active.order(:name, :id)
    term = Sanitize::Text.for(search)
    scope = scope.where("LOCATE(?, items.name) > 0", term) if term.present?

    result = Paginate.for(
      scope: scope,
      page: page,
      per_page: per_page
    )

    {
      items: result[:records].map { |item| Items::Serialize.for(item: item) },
      pagination: result[:pagination]
    }
  end
end
