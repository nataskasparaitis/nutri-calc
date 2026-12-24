# frozen_string_literal: true

class CreateStores < ActiveRecord::Migration[8.1]
  def change
    create_table :stores do |t|
      t.string :source, limit: 32, null: false
      t.string :area, limit: 100, null: false, default: ""
      t.timestamps
      t.index [ :source, :area ], unique: true
    end
  end
end
