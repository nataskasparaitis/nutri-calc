# frozen_string_literal: true

namespace :catalog do
  desc "Preview estimates for plain raw produce. APPLY=1 queues them for admin review."
  task suggest_estimates: :environment do
    puts JSON.pretty_generate(Catalog::Composition.suggest(apply: ENV["APPLY"] == "1"))
  end
end
