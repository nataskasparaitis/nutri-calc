# frozen_string_literal: true

class Menus::Assortment
  BOX = /\A(?:ALI šokoladinė · Dovanų rinkinys\b|Mon Ami · .+ asorti\b|Crustum · MACARONS 16 vnt\. dėžutė\z)/i
  MEALS = [
    "KFC · KFC Nuggets + padažai",
    "Fresh Post · Salotos su kumpiu ir feta sūriu+trinta pievagrybių sriuba"
  ].freeze

  def self.fill(row)
    name = row[:name]
    box = BOX.match?(name)
    return row unless box || MEALS.include?(name)
    return row if row.slice(*Item::PORTION_NUTRIENTS, *Item::LABEL_FIELDS).compact.any?

    source = row.fetch(:nutrition_source).merge("configurable" => true, "assortment" => box)
    row.merge(nutrition_source: source, menu_note: "Select the foods you ate. Only labelled menu items are listed.")
  end
end
