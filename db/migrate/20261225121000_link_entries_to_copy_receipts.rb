class LinkEntriesToCopyReceipts < ActiveRecord::Migration[8.1]
  def change
    add_reference :food_log_entries, :food_log_copy, foreign_key: { on_delete: :nullify }
  end
end
