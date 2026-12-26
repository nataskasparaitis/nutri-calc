# frozen_string_literal: true

namespace :catalog do
  desc "Suggest categories for legacy foods in Other foods. Set APPLY=1 to save."
  task categorize: :environment do
    counts = Hash.new(0)
    Item.where(category: "other").in_batches(of: 500) do |batch|
      paths = StoreItem.where(item_id: batch.select(:id)).where("source_url LIKE ?", "%/produktai/%")
        .order(:id).pluck(:item_id, :source_url).to_h
      groups = batch.pluck(:id, :name).group_by do |id, name|
        Items::Category.for(name: name, source_url: paths[id])
      end
      groups.each do |slug, rows|
        counts[slug] += rows.size
        next if slug == "other" || ENV["APPLY"] != "1"

        batch.where(id: rows.map(&:first)).update_all(category: slug)
      end
    end
    puts counts.to_json
  end
end
