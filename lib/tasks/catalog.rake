# frozen_string_literal: true

namespace :catalog do
  desc "Report possible duplicates without changing any foods"
  task duplicates: :environment do
    puts JSON.pretty_generate(Catalog::Duplicates.new.report)
  end
end
