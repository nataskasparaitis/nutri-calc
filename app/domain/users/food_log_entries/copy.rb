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

      entries = user.food_log_entries.preload(:item, :recipe).lock
      sources = id ? [ entries.find(id) ] : entries.where(eaten_on: from).order(:id)
      receipt = FoodLogCopy.create!(user: user, request_key: key, operation: operation, entry_ids: [])
      sources.each_slice(250) do |batch|
        FoodLogEntry.insert_all!(batch.map { |source| attributes_for(source, receipt) })
      end
      # Bulk insertion skips the callback that tracks incomplete ingredient labels.
      ids = []
      user.food_log_entries.where(food_log_copy_id: receipt.id).find_in_batches(batch_size: 250) do |copies|
        Nutrition::DiaryRepair.new(copies).call
        ids.concat(copies.map(&:id))
      end
      receipt.update!(entry_ids: ids)
      ids
    end
  end

  private

  def attributes_for(source, receipt)
    # Validate against current ownership and retirement before bulk insertion.
    # Preserve the snapshot rather than recalculating it from today's labels.
    copy = FoodLogEntry.new(user: user, item: source.item, recipe: source.recipe, eaten_on: to,
      meal: source.meal, portions: source.portions, grams: source.grams, millilitres: source.millilitres, batch_fraction: source.batch_fraction, nutrition_snapshot: source.nutrition_snapshot)
    copy.validate!
    copy.attributes.slice("user_id", "item_id", "recipe_id", "eaten_on", "meal", "grams", "millilitres", "batch_fraction", "portions", "nutrition_snapshot")
      .merge("food_log_copy_id" => receipt.id)
  end
end
