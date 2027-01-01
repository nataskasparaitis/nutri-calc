# frozen_string_literal: true

class Menus::Import
  def initialize(source, apply: false)
    @source = source
    @apply = apply
  end

  def call
    rows = Retail::Client.with_session { @source.read }
    raise "No usable menu items found" if rows.empty?

    products = rows.map { |row| Menus::Assortment.fill(Menus::RetailMatch.fill(row)) }
    counts = Item.transaction { products.map { |row| publish(row) }.tally }
    { applied: @apply, counts: counts, skipped: @source.skipped }
  end

  private

  def publish(row)
    item = Item.lock.find_or_initialize_by(menu_url: row.fetch(:menu_url))
    if item.persisted?
      return :protected if item.deleted_at? || item.protected_label? || item.restaurant != row.fetch(:restaurant)
      fields = item.weighed_menu? ? Item::NUTRIENTS : Item::PORTION_NUTRIENTS
      return :protected if fields.any? { |key| item[key] && !row[key] }
      row = row.except(:image_url) if row[:image_url].blank?
    end
    item.assign_attributes(row)
    return :unchanged unless item.changed?
    unless item.valid?
      @source.skipped << { url: item.menu_url, reason: item.errors.full_messages.to_sentence }
      return :conflict
    end

    action = item.new_record? ? :created : :updated
    item.save! if @apply
    action
  end
end
