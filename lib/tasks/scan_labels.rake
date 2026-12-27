# frozen_string_literal: true

namespace :catalog do
  desc "Read packaging photos locally. JSON Lines output is unverified evidence."
  task scan_labels: :environment do
    path = ENV["PHOTO_FILE"]
    scope = Item.active.order(:id)
    if ENV["ITEM_ID"]
      scope = scope.where(id: Integer(ENV["ITEM_ID"]))
    else
      abort "Set ITEM_ID for a local photo" if path
      limit = Integer(ENV.fetch("LIMIT", "20"))
      abort "LIMIT must be 1 to 200" unless (1..200).cover?(limit)
      scope = scope.where("id > ?", Integer(ENV.fetch("AFTER_ID", "0"))).where.not(image_url: nil).limit(limit)
    end
    scope.each do |item|
      row = Catalog::PackageScan.call(item, path: path)
      puts JSON.generate(row || { item_id: item.id, status: "unavailable" })
    end
  end
end
