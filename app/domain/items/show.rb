# frozen_string_literal: true

class Items::Show
  include Interactor::Initializer

  initialize_with_keyword_params :id

  def run
    Item.active.find(id)
  end
end
