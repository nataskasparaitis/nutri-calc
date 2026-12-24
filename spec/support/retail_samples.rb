module RetailSamples
  def product_url(sku = 150511)
    "https://www.rimi.lt/e-parduotuve/lt/produktai/duona/p/#{sku}"
  end

  def sample_page(name = 150511)
    Nokogiri::HTML(Rails.root.join("spec/fixtures/retail/#{name}.html").read, nil, "UTF-8")
  end
end

RSpec.configure { |config| config.include RetailSamples }
