# frozen_string_literal: true

class ListingReview < ApplicationRecord
  belongs_to :user, optional: true
  belongs_to :import_row, optional: true
  belongs_to :store
  belongs_to :item, optional: true

  validates :decision, inclusion: { in: %w[link separate reject] }

  def self.with_revisions(rows)
    keys = rows.map { |row| [ row.retail_import.store_id, row.proposal.fetch("external_id") ] }
    return [] if keys.empty?

    revisions = where([ :store_id, :external_id ] => keys).group(:store_id, :external_id).maximum(:id)
    rows.zip(keys).map { |row, key| row.details.merge(revision: revisions[key]) }
  end

  def self.for_row(row)
    where(store: row.retail_import.store, external_id: row.proposal.fetch("external_id")).order(id: :desc)
  end

  def self.rejected(store, external_id)
    where(store: store, external_id: external_id, decision: "reject").pluck(:item_id)
  end
end
