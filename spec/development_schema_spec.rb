require "rails_helper"

RSpec.describe "Development schema reload" do
  it "discards cached columns before reloaded models read the diary schema" do
    prepare = nil
    allow(Rails.env).to receive(:development?).and_return(true)
    allow(Rails.application.config).to receive(:to_prepare) { |&block| prepare = block }
    load Rails.root.join("config/initializers/development_schema.rb")

    cache = ActiveRecord::Base.connection_pool.schema_cache
    table = FoodLogEntry.table_name
    cache.columns(table)
    expect(cache.cached?(table)).to be(true)
    prepare.call
    expect(cache.cached?(table)).to be(false)
    expect(cache.columns_hash(table)).to include("grams", "millilitres")
  end
end
