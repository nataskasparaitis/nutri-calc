# frozen_string_literal: true

class Users::Recipes::Create
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :attributes

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i
    user.recipes.create!(attributes.slice(:name, :category, :visibility, :description, :image_url, :cooked_weight_grams, :serving_grams, :serving_name))
  end
end
