# frozen_string_literal: true

class Catalog::Launch
  def self.call(user:, operation:, source:, dry_run:)
    stores = Store.where(area: "", enabled: true).order(:id)
    stores = stores.where(source: source) unless source == "all"
    raise CatalogRun::Conflict if stores.empty?

    ApplicationRecord.transaction do
      stores.map { |store| CatalogRun.reserve!(store: store, user: user, operation: operation, dry_run: dry_run) }
    end
  end

  def self.perform(id)
    run = CatalogRun.find(id)
    Catalog::Runner.new(run, Catalog::Importer.new(run)).call
    run.reload.details
  end
end
