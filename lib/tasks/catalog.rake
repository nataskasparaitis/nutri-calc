# frozen_string_literal: true

namespace :catalog do
  desc "Discover new groceries for one source or all. Set ADMIN_EMAIL and use APPLY=1 to publish"
  task :import, [ :source ] => :environment do |_, args|
    Catalog::Command.start("import", args[:source])
  end

  %w[refresh_prices refresh_products recover_nutrition find_nutrition].each do |operation|
    desc "Run #{operation} for one store or all. Set ADMIN_EMAIL and use APPLY=1 to publish"
    task operation, [ :source ] => :environment do |_, args|
      Catalog::Command.start(operation, args[:source])
    end
  end

  desc "Pause at the last committed checkpoint"
  task :pause, [ :id ] => :environment do |_, args|
    CatalogRun.find(args.fetch(:id)).pause!
  end

  desc "Resume a paused or stale catalog run"
  task :resume, [ :id ] => :environment do |_, args|
    Catalog::Command.resume(args.fetch(:id))
  end

  desc "Release a paused or stale catalog run without undoing completed work"
  task :cancel, [ :id ] => :environment do |_, args|
    CatalogRun.find(args.fetch(:id)).cancel!
  end

  desc "Show recent catalog checkpoints and estimated seconds remaining"
  task status: :environment do
    puts JSON.pretty_generate(CatalogRun.includes(:store).order(id: :desc).limit(20).map(&:details))
  end

  desc "Preview matching labels on other package sizes. APPLY=1 queues suggestions for admin review"
  task suggest_sizes: :environment do
    puts JSON.pretty_generate(Catalog::OtherPack.suggest(apply: ENV["APPLY"] == "1"))
  end

  desc "Preview explicit package weights on volume listings. Set APPLY=1 to fill missing weights"
  task repair_packs: :environment do
    puts JSON.pretty_generate(Catalog::PackRepair.call(apply: ENV["APPLY"] == "1"))
  end

  desc "Report possible duplicates without changing any foods"
  task duplicates: :environment do
    puts JSON.pretty_generate(Catalog::Duplicates.new.report)
  end
end
