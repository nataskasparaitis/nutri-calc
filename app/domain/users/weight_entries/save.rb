# frozen_string_literal: true

class Users::WeightEntries::Save
  include Interactor::Initializer

  initialize_with_keyword_params :user, :id, :attributes

  def run
    user.with_lock do
      entry = id ? user.weight_entries.find(id) : user.weight_entries.build
      entry.update!(attributes.slice(:kilograms, :measured_on))
      entry
    end
  end
end
