# frozen_string_literal: true

module Menus::ProductMap
  private

  def links(url, resource)
    xml = Nokogiri::XML(@client.download(url, remaining: 3)) { |config| config.strict.nonet }
    xml.remove_namespaces!.xpath("//#{resource}/loc").map { |link| link.text.strip }.select { |href| allowed?(href) }.uniq
  end

  def photo(detail)
    value = detail.at_css('meta[property="og:image"]')&.[]("content").to_s.sub(/\Ahttp:/, "https:")
    URI::DEFAULT_PARSER.escape(value, /[^\x21-\x7e]/) if value.start_with?("https://")
  end
end
