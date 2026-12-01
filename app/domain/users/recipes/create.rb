# frozen_string_literal: true

class Users::Recipes::Create
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :name

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i
    user.recipes.create!(user_id: user_id, name: name)
  end
end
