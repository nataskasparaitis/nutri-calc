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
      proposed: @match.proposed.except("barcode").transform_values(&:to_f), source_unit: source_unit,
      suggested_barcode: @match.proposed["barcode"], current_source: item.nutrition_source,
      unit: current.empty? ? source_unit : unit(item), can_accept: compatible?(item)
    }
  end

  def decide!(decision, reviewer)
    raise Users::Errors::AccessDenied unless reviewer.admin?
    options = unit_review ? Catalog::UnitReview::DECISIONS.keys : [ "accept" ]
    raise ActionController::ParameterMissing, :decision unless decision == "dismiss" || options.include?(decision)

    @match.with_lock do
      raise Changed unless @match.state == "pending"

      if decision != "dismiss"
        apply!(decision)
        @match.update!(state: "accepted", reviewer: reviewer)
      else
        @match.update!(state: "dismissed", reviewer: reviewer)
      end
    end
  end

  private

  def unit_review
    Catalog::UnitReview.new(@match) if @match.reason == Catalog::UnitReview::REASON
  end

  def apply!(decision)
    # Lock both foods in a stable order for reciprocal catalog suggestions.
    id = @match.item_id
    donor_id = @match.source_url.delete_prefix("/foods/").to_i if @match.source == "catalog"
    foods = Item.active.where(id: [ id, donor_id ].compact).order(:id).lock.index_by(&:id)
    item = foods[id]
    raise Changed unless item && compatible?(item)

    return unit_review.apply!(item, decision) if unit_review
    return correction.apply!(item) if correction

    if donor_id
      donor = foods[donor_id]
      raise Changed unless donor && !donor.nutrition_estimate && donor.name == @match.source_name &&
        @match.proposed.all? { |key, value| donor[key] == value.to_d }
      raise Changed if @match.reason == "different_pack" && !Catalog::OtherPack.compatible?(item, donor)
    end
    values = @match.additions
    if @match.source == "composition"
      values[:nutrition_estimate] = { name: @match.source_name, url: @match.source_url }
    end
    item.update!(values)
  end

  def correction
    Catalog::LabelCorrection.new(@match) if @match.reason == Catalog::LabelCorrection::REASON
  end

  def compatible?(item)
    return false unless @match.baseline == NutritionMatch.baseline_for(item)
    return unit_review.compatible?(item) if unit_review
    return correction.compatible?(item) if correction

    if @match.source == "composition"
      record = Catalog::Composition.lookup(item)
      return false unless record && record[:url] == @match.source_url && record[:name] == @match.source_name &&
        record[:nutrients].stringify_keys == @match.proposed
    end

    item.slice(*Item::LABEL_FIELDS).compact.empty? || unit(item) == source_unit
  end

  def source_unit
    return if unit_review

    @match.proposed.keys.any? { |key| key.end_with?("_100ml") } ? "ml" : "g"
  end

  def unit(item)
    item.volume_label? ? "ml" : "g"
  end
end
