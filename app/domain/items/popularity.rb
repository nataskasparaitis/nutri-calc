# frozen_string_literal: true

class Items::Popularity
  # The unique (user_id, item_id) index guarantees one vote per person.
  # Aggregate before joining so diary entries and personal filters can't change the totals.
  def self.apply(scope, rank: true)
    totals = FavoriteItem.group(:item_id).select("item_id, COUNT(*) AS saves")
    counted = scope.joins("LEFT JOIN (#{totals.to_sql}) AS votes ON votes.item_id = items.id")
      .select("#{scope.table_name}.*, COALESCE(votes.saves, 0) AS favorite_count")

    rank ? counted.order("favorite_count DESC") : counted
  end
end
