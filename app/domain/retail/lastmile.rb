# Seller-restricted inspection only. No verified repeatable public IKI feed is
# available, so this adapter is deliberately absent from Sources::PROVIDERS.
class Retail::Lastmile
  def self.inspect_row(store, row)
    return :wrong_seller unless store.source == "lastmile" && row[:seller] == "IKI"
    return :unverified_area unless store.area.present? && store.area == row[:area] && row[:branch].present?
    return :unavailable unless row[:available] == true
    return :missing_price unless row[:price_cents].is_a?(Integer) && row[:price_cents].positive?

    :unverified_source
  end
end
