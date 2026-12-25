# frozen_string_literal: true

# The public storefront stores object keys and values as indices in a JSON table.
# Resolve one level at a time so that cyclic references cannot recurse.
class Retail::BarboraData
  PREFIX = "window.__reactRouterContext.streamController.enqueue("

  def initialize(page)
    script = page.css("script").find { |node| node.content.start_with?(PREFIX) }
    raise Retail::Client::Failure unless script

    json = script.content.delete_prefix(PREFIX).strip.sub(/\);?\z/, "")
    @values = JSON.parse(JSON.parse(json))
    raise Retail::Client::Failure unless @values.is_a?(Array)
  rescue JSON::ParserError, TypeError
    raise Retail::Client::Failure
  end

  def objects
    @objects ||= @values.grep(Hash).map { |row| expand(row) }
  end

  def image(row)
    index = Array(row["imagesOriginal"]).first
    @values[index] if index.is_a?(Integer) && index >= 0
  end

  def expand(row)
    row.each_with_object({}) do |(key, index), result|
      next unless key.match?(/\A_\d+\z/) && index.is_a?(Integer) && index >= 0

      field = @values[key.delete_prefix("_").to_i]
      result[field] = @values[index] if field.is_a?(String)
    end
  end
end
