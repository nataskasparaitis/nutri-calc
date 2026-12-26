# frozen_string_literal: true

class Catalog::MatchReview
  class Changed < StandardError; end

  def initialize(match)
    @match = match
  end

  def details
    item = @match.item
    current = item.attributes.slice(*Item::LABEL_FIELDS.map(&:to_s)).compact
    {
      id: @match.id, item_id: item.id, name: item.name, pack: item.package_attributes,
      source: @match.source, source_name: @match.source_name, source_url: @match.source_url,
      source_pack: (Catalog::OtherPack.parse(@match.source_name).last if @match.reason == "different_pack"),
      reason: @match.reason, current: current.transform_values(&:to_f),
      proposed: @match.proposed.transform_values(&:to_f), source_unit: source_unit,
      unit: current.empty? ? source_unit : unit(item), can_accept: compatible?(item)
    }
  end

  def decide!(decision, reviewer)
    raise Users::Errors::AccessDenied unless reviewer.admin?
    raise ActionController::ParameterMissing, :decision unless %w[accept dismiss].include?(decision)

    @match.with_lock do
      raise Changed unless @match.state == "pending"

      if decision == "accept"
        apply!
        @match.update!(state: "accepted", reviewer: reviewer)
      else
        @match.update!(state: "dismissed", reviewer: reviewer)
      end
    end
  end

  private

  def apply!
    # Lock both foods in a stable order for reciprocal catalog suggestions.
    id = @match.item_id
    donor_id = @match.source_url.delete_prefix("/foods/").to_i if @match.source == "catalog"
    foods = Item.active.where(id: [ id, donor_id ].compact).order(:id).lock.index_by(&:id)
    item = foods[id]
    raise Changed unless item && compatible?(item)

    if donor_id
      donor = foods[donor_id]
      raise Changed unless donor && donor.name == @match.source_name &&
        @match.proposed.all? { |key, value| donor[key] == value.to_d }
      raise Changed if @match.reason == "different_pack" && !Catalog::OtherPack.compatible?(item, donor)
    end
    item.update!(@match.additions)
  end

  def compatible?(item)
    @match.baseline == NutritionMatch.baseline_for(item) &&
      (item.slice(*Item::LABEL_FIELDS).compact.empty? || unit(item) == source_unit)
  end

  def source_unit
    @match.proposed.keys.any? { |key| key.end_with?("_100ml") } ? "ml" : "g"
  end

  def unit(item)
    item.volume_label? ? "ml" : "g"
  end
end
