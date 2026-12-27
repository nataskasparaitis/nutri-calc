# frozen_string_literal: true

namespace :catalog do
  desc "Preview nutrition corrections. Set APPLY=1 to queue or apply eligible evidence."
  task review_labels: :environment do
    sources = Catalog::LabelSources.new(facts: ENV["OFF_PRODUCTS_JSONL"], manufacturers: ENV["LABEL_FILE"],
      shops: ENV["SHOPS"] == "1", photos: ENV["PHOTO_RESULTS"])
    review = Catalog::LabelReview.new(trusted_hosts: ENV.fetch("TRUSTED_LABEL_HOSTS", "").split(","),
      apply: ENV["APPLY"] == "1")
    scope = Item.active
    scope = scope.where(id: Integer(ENV["ITEM_ID"])) if ENV["ITEM_ID"]
    Retail::Client.with_session do
      Catalog::LabelAudit.new(sources: sources).each(scope) do |item, row|
        next if row[:evidence].empty?

        puts JSON.generate(row.merge(decisions: review.call(item, row)))
      end
    end
  end
end
