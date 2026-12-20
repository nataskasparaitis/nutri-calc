# frozen_string_literal: true

class Users::FoodLogEntries::Destroy
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :id

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i

    user.food_log_entries.find(id).destroy!
  end
end
