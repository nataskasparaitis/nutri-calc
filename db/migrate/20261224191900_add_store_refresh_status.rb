# frozen_string_literal: true

class AddStoreRefreshStatus < ActiveRecord::Migration[8.1]
  def change
    change_table :stores, bulk: true do |t|
      t.datetime :last_attempt_at
      t.datetime :last_success_at
      t.datetime :last_failure_at
      t.datetime :next_check_at
      t.integer :refresh_cursor, default: 0, null: false, limit: 8
    end
  end
end
