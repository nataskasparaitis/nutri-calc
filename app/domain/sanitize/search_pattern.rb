# frozen_string_literal: true

module Sanitize
  module SearchPattern
    # LIKE uses the catalog's case- and accent-insensitive MySQL collation.
    def self.for(text)
      "%#{ActiveRecord::Base.sanitize_sql_like(Text.for(text))}%"
    end
  end
end
