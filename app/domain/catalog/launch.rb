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
    operation = { "import" => Catalog::Importer, "find_nutrition" => Catalog::FindNutrition }.fetch(run.operation, Catalog::Refresh)
    Catalog::Runner.new(run, operation.new(run)).call
    run.reload.details
  end
end
