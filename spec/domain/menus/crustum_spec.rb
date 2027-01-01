# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::Crustum do
  it "reads Lithuanian kg and g labels, deduplicates links and never uses an assumed weight" do
    client = instance_double(Retail::Client)
    source = described_class.new(client)
    root = "https://www.crustum.lt"
    category = "#{root}/kategorija/cakes/"
    links = %w[one two three four five].map { |slug| "#{root}/#{slug}/" }
    allow(client).to receive(:get).with(described_class::INDEX).and_return(Nokogiri::HTML(%(<a href="#{category}"></a>)))
    listing = (links + [ "https://example.org/item/" ]).map { |link| %(<li class="product"><a href="#{link}"></a></li>) }.join
    allow(client).to receive(:get).with(category).and_return(Nokogiri::HTML(listing * 2))
    cake = <<~HTML
      <div class="inner-hero"><img src="#{root}/p.jpg"></div>
      <h1 class="inner-hero__title">Cake</h1><p class="inner-hero__paragraph">Gaminio svoris 0,73 kg</p>
      <div class="ingredients"><h3>100 g produkto maistingumas:</h3>
      #{described_class::LABELS.values.map do |label|
        value = label.start_with?("ener") ? "800 kJ / 191 kcal" : "1,5 g"
        %(<li class="ingredients__item"><b class="ingredients__name">#{label.upcase}</b><i class="ingredients__qty">#{value}</i></li>)
      end.join}
      </div>
    HTML
    expect(client).to receive(:get).with(links[0]).once.and_return(Nokogiri::HTML(cake))
    allow(client).to receive(:get).with(links[1]).and_return(Nokogiri::HTML(cake.sub("0,73 kg", "110 g").sub("Cake", "Bun")))
    allow(client).to receive(:get).with(links[2]).and_return(Nokogiri::HTML('<h1 class="inner-hero__title">Coffee</h1>'))
    allow(client).to receive(:get).with(links[3]).and_return(Nokogiri::HTML(cake.sub("Cake", "DOVANĖLIŲ RINKINIAI")))
    allow(client).to receive(:get).with(links[4]).and_return(Nokogiri::HTML(cake.sub("0,73 kg", "~2,2 kg").sub("Cake", "Pie")))
    expect(source.read).to contain_exactly(
      include(name: "Crustum · Cake", package_weight_grams: 730, calories_per_portion: 1394.3, salt_per_portion: 10.95),
      include(name: "Crustum · Bun", package_weight_grams: 110, calories_per_portion: 210.1),
      include(name: "Crustum · Pie", package_weight_grams: nil, menu_note: /Per 100 g/),
      include(name: "Crustum · Coffee", package_weight_grams: nil, menu_note: /No nutrition/))
    expect(source.skipped.one?).to be(true)
  end
end
