# frozen_string_literal: true

# Decode the single public product object without executing the page's scripts.
# LastMile serializes object references as $R[n]= and booleans as !0 or !1.
class Retail::LastmileData
  TOKEN = /"(?:[^"\\]++|\\.)*+"|\$R\[\d+\]=|![01]|\w+(?=:)/
  IKI_ID = "CvKfTzV4TN5U8BTMF1Hl"

  def self.read(page)
    sections = page.css("script").filter_map do |script|
      script.content.split(/product:\$R\[\d+\]=/, 2)[1]
    end
    raise Retail::Lastmile::Unsupported unless sections.one?

    body, _, seller = sections.first.partition(",chainSlug:")
    raise Retail::Lastmile::Unsupported unless seller.start_with?('"IKI",')

    product = JSON.parse(body.gsub(TOKEN) { |token| json_token(token) })
    raise Retail::Lastmile::Unsupported unless product.is_a?(Hash) && product["chainId"] == IKI_ID

    product
  rescue JSON::ParserError
    raise Retail::Lastmile::Unsupported
  end

  def self.json_token(token)
    case token[0]
    when '"' then token.gsub("\\x3C", "\\u003C")
    when "$" then ""
    when "!" then token == "!0" ? "true" : "false"
    else token.to_json
    end
  end
  private_class_method :json_token
end
