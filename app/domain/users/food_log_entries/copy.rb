# frozen_string_literal: true

class Users::FoodLogEntries::Copy
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :id, :from, :to, :key

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i

    raise ActionController::ParameterMissing, :idempotency_key unless key.match?(/\A[\w.-]{1,100}\z/)
    raise ActionController::ParameterMissing, :to if from == to

    user.with_lock do
      operation = "#{id}:#{from}:#{to}"
      receipt = FoodLogCopy.find_by(user: user, request_key: key)
      if receipt
        raise ActionController::ParameterMissing, :idempotency_key unless receipt.operation == operation

        next receipt.entry_ids
      end

      entries = user.food_log_entries.lock
      sources = id ? [ entries.find(id) ] : entries.where(eaten_on: from).order(:id)
      ids = sources.map do |source|
        copy = source.dup
        copy.eaten_on = to
        copy.save!
        copy.id
      end
      FoodLogCopy.create!(user: user, request_key: key, operation: operation, entry_ids: ids)
      ids
    end
  end
end
