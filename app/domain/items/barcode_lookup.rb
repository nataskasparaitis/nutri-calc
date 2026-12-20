# frozen_string_literal: true

class Items::BarcodeLookup
  include Interactor::Initializer

  initialize_with_keyword_params :barcode, :external

  def run
    item = Item.active.find_by(gtin: barcode.rjust(14, "0"))
    return { status: "local", item: Items::Serialize.for(item: item) } if item
    return { status: "not_found" } unless external

    Items::OpenFoodFacts.for(barcode: barcode)
  end
end
