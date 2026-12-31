# Only incomplete labels need a reverse lookup. A saved recipe can include foods
# that no longer appear in the recipe or that were added to just this log.
class DiaryNutritionGap < ApplicationRecord
  def self.entries_for(item_id)
    FoodLogEntry.where(id: where(item_id: item_id).select(:food_log_entry_id))
  end

  def self.sync(entry_ids, pending)
    keys = %i[item_id food_log_entry_id]
    existing = where(food_log_entry_id: entry_ids).pluck(*keys)
    obsolete = existing - pending
    where(keys => obsolete).delete_all if obsolete.any?
    additions = pending - existing
    insert_all!(additions.map { |pair| keys.zip(pair).to_h }) if additions.any?
  end
end
