# frozen_string_literal: true

class RemoveFiber < ActiveRecord::Migration[8.1]
  FIELDS = %w[fiber_per_100g fiber_per_100ml].freeze

  class Entry < ActiveRecord::Base
    self.table_name = "food_log_entries"
  end

  class Preview < ActiveRecord::Base
    self.table_name = "import_rows"
  end

  class Match < ActiveRecord::Base
    self.table_name = "nutrition_matches"
  end

  def up
    clean_history
    remove_columns :items, *FIELDS
  end

  def clean_history
    transaction do
      remove_keys(:users, :nutrition_goals, %w[fiber])
      remove_keys(:catalog_snapshots, :recorded)
      remove_keys(:catalog_entries, :payload)
      remove_keys(:import_rows, :proposal)
      clean_previews
      clean_diary
      # If two suggestions become identical, keep an existing decision authoritative.
      clean_matches(Match.where.not(state: "pending"))
      clean_matches(Match.where(state: "pending"))
    end
  end

  private

  def remove_keys(table, field, keys = FIELDS)
    paths = keys.map { |key| "'$.#{key}'" }.join(", ")
    execute <<~SQL
      UPDATE #{table} SET #{field} = JSON_REMOVE(#{field}, #{paths})
      WHERE JSON_CONTAINS_PATH(#{field}, 'one', #{paths})
    SQL
  end

  def clean_previews
    Preview.where("evidence LIKE '%fiber%'").find_each do |preview|
      evidence = preview.evidence
      evidence.fetch("candidates", []).each do |candidate|
        %w[agree differ].each { |key| candidate[key] -= FIELDS if candidate[key] }
      end
      preview.update_columns(evidence: evidence)
    end
  end

  def clean_diary
    Entry.where("nutrition_snapshot LIKE '%fiber%'").find_each do |entry|
      snapshot = entry.nutrition_snapshot
      snapshot.fetch("totals").delete("fiber")
      snapshot.dig("batch", "ingredients")&.each { |row| row.fetch("per_100g").delete("fiber") }
      entry.update_columns(nutrition_snapshot: snapshot)
    end
  end

  def clean_matches(scope)
    scope.where("baseline LIKE '%fiber%' OR proposed LIKE '%fiber%'").find_each do |match|
      baseline = match.baseline.except(*FIELDS)
      proposed = match.proposed.except(*FIELDS)
      # Rebuild the review identity so another scan respects historical decisions.
      evidence = [ match.item_id, match.source, match.source_url, match.source_name, baseline.sort, proposed.sort ]
      fingerprint = Digest::SHA256.hexdigest(evidence.to_json)
      duplicate = Match.where.not(id: match.id).exists?(fingerprint: fingerprint)
      changes = { baseline: baseline, proposed: proposed }
      changes[:fingerprint] = fingerprint unless duplicate
      if match.state == "pending" && (duplicate || proposed.keys.none? { |key| baseline[key].nil? })
        changes[:state] = "superseded"
      end
      match.update_columns(changes)
    end
  end
end
