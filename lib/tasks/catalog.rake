# frozen_string_literal: true

namespace :catalog do
  desc "Download the Open Food Facts bulk export and prepare a regional extract"
  task :download_facts do
    dump = ENV.fetch("OFF_DUMP", "tmp/openfoodfacts-products.jsonl.gz")
    sh "curl", "--fail", "--location", "--proto", "=https", "--retry", "3",
      "--user-agent", "NutriCalc/1.0 (https://github.com/nataskasparaitis/nutri-calc)",
      "--output", "#{dump}.part", "https://static.openfoodfacts.org/data/openfoodfacts-products.jsonl.gz"
    File.rename("#{dump}.part", dump)
    Rake::Task["catalog:extract_facts"].invoke
  end

  desc "Stream an existing Open Food Facts JSONL or JSONL.gz file into a regional extract"
  task extract_facts: :environment do
    extract = Catalog::RegionalFacts.new(markets: ENV.fetch("OFF_MARKETS", "en:lithuania"))
    result = extract.extract(ENV.fetch("OFF_DUMP", "tmp/openfoodfacts-products.jsonl.gz"),
      ENV.fetch("OFF_PRODUCTS_JSONL", "tmp/regional-facts.jsonl"))
    puts JSON.pretty_generate(result)
  end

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

  desc "Preview missing package measurements. Set APPLY=1 to fill agreeing foods and shop listings"
  task recover_packs: :environment do
    puts JSON.pretty_generate(Catalog::MissingPack.call(apply: ENV["APPLY"] == "1"))
  end

  desc "Report possible duplicates without changing any foods"
  task duplicates: :environment do
    puts JSON.pretty_generate(Catalog::Duplicates.new.report)
  end

  desc "Count pending product photos. Set APPLY=1 to index them"
  task index_photos: :environment do
    Catalog::PhotoIndex.call(apply: ENV["APPLY"] == "1")
  end
end
