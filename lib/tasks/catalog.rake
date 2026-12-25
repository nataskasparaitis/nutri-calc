# frozen_string_literal: true

namespace :catalog do
  desc "Show recent catalog checkpoints and estimated seconds remaining"
  task status: :environment do
    puts JSON.pretty_generate(CatalogRun.includes(:store).order(id: :desc).limit(20).map(&:details))
  end

  desc "Report possible duplicates without changing any foods"
  task duplicates: :environment do
    puts JSON.pretty_generate(Catalog::Duplicates.new.report)
  end
end
