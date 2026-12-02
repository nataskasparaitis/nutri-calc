# frozen_string_literal: true

class Items::Index
  include Interactor::Initializer

  initialize_with_keyword_params :page, :per_page

  def run
    result = Paginate.for(
      scope: Item.active.order(:name, :id),
      page: page,
      per_page: per_page
    )

    {
      items: result[:records].map { |item| Items::Serialize.for(item: item) },
      pagination: result[:pagination]
    }
  end
end
