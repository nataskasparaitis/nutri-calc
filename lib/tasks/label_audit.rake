# frozen_string_literal: true

namespace :catalog do
  desc "Read-only nutrition label audit, one JSON object per food"
  task audit_labels: :environment do
    sources = Catalog::LabelSources.new(facts: ENV["OFF_PRODUCTS_JSONL"], manufacturers: ENV["LABEL_FILE"],
      shops: ENV["SHOPS"] == "1")
    scope = Item.active
    scope = scope.where(id: Integer(ENV["ITEM_ID"])) if ENV["ITEM_ID"]
    Retail::Client.with_session do
      Catalog::LabelAudit.new(sources: sources).each(scope) { |_, row| puts JSON.generate(row) }
    end
  end
end
