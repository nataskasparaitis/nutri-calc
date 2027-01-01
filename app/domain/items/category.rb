# frozen_string_literal: true

# Shop departments take precedence over a name guess. Never use a shop's raw
# category string as an application category or overwrite a moderator's edit.
class Items::Category
  ROOTS = {
    "produce" => %w[vaisiai-darzoves-ir-geles darzoves-ir-vaisiai],
    "dairy" => %w[pieno-produktai-ir-kiausiniai pieno-gaminiai-kiausiniai-ir-majonezas],
    "bakery" => %w[duonos-gaminiai- duona-ir-kepiniai duonos-gaminiai-ir-konditerija],
    "meat_fish" => %w[mesa-ir-zuvis- mesa-zuvis-ir-kulinarija],
    "frozen" => %w[saldytas-maistas],
    "pantry" => %w[bakaleja],
    "snacks" => %w[saldumynai-ir-uzkandziai],
    "drinks" => %w[gerimai],
    "alcohol" => %w[alkoholiniai-ir-nealkoholiniai-gerimai alcohol],
    "prepared" => %w[rimi-konditerija-ir-kulinarija],
    "baby" => %w[vaiku-ir-kudikiu-prekes kudikiu-ir-vaiku-prekes],
    "plant_based" => %w[augaliniai-produktai]
  }.freeze
  ALL = [ *ROOTS.keys, "restaurants", "other" ].freeze
  GROUPS = {
    "alcohol" => /\A(?:nealkoholiniai-gerimai|alus|vynas|sidras-ir-kokteiliai|stiprieji-alkoholiniai-gerimai)\z/,
    "snacks" => /\A(?:saldumynai|sausainiai-|traskuciai-|baltyminiai-batoneliai)/,
    "prepared" => /\A(?:kulinarija|paruostas-maistas)/,
    "plant_based" => /\Aaugaliniai-produktai\z/
  }.freeze

  # Use the complete visible collection, before category filtering and pagination.
  def self.filters_for(collection)
    categories, restaurants = collection.distinct.pluck("items.category", "items.restaurant").transpose
    available = ALL & Array(categories)
    { available_categories: available, available_restaurants: Array(restaurants).compact.sort,
      has_other_foods: available.include?("other") }
  end

  def self.for(name:, category: nil, source_url: nil, **)
    path = category.to_s.delete_prefix("/").sub(%r{\Ac/[^/]+/}, "")
    path = source_url.to_s.partition("/produktai/").last if path.empty?
    root, group = path.split("/", 3)
    by_group = GROUPS.find { |_, pattern| pattern.match?(group) }
    return by_group.first if by_group

    department = ROOTS.find { |_, roots| roots.include?(root) }
    # Some stores shelve zero-proof alternatives under the general drinks aisle.
    return "alcohol" if department&.first == "drinks" && Items::CategoryName.for(name) == "alcohol"
    return department.first if department

    Items::CategoryName.for(name)
  end
end
