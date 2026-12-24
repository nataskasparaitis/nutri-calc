# frozen_string_literal: true

class ListingReview < ApplicationRecord
  belongs_to :user, optional: true
  belongs_to :import_row, optional: true
  belongs_to :store
  belongs_to :item, optional: true

  validates :decision, inclusion: { in: %w[link separate reject] }

  def self.for_row(row)
    where(store: row.retail_import.store, external_id: row.proposal.fetch("external_id")).order(id: :desc)
  end

  def self.rejected(store, external_id)
    where(store: store, external_id: external_id, decision: "reject").pluck(:item_id)
  end
end
