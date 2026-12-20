# frozen_string_literal: true

class Users::WeightEntries::Serialize
  include Interactor::Initializer

  initialize_with_keyword_params :entry

  def run
    { id: entry.id, measured_on: entry.measured_on.iso8601, kilograms: entry.kilograms.to_f }
  end
end
