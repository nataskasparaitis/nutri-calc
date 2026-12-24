# Seed national listings without creating duplicates on subsequent runs.
Store::SOURCES.each_key { |source| Store.find_or_create_by!(source: source, area: "") }
