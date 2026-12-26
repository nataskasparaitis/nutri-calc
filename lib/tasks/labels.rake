# frozen_string_literal: true

namespace :catalog do
  desc "Preview manufacturer JSONL labels. APPLY=1 queues them for review"
  task manufacturer_labels: :environment do
    result = Catalog::EvidenceFile.read(ENV.fetch("LABEL_FILE"), provider: Catalog::ManufacturerLabel,
      apply: ENV["APPLY"] == "1")
    puts JSON.pretty_generate(result)
  end
end
