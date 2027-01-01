# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::BurgerKing do
  let(:client) { instance_double(Retail::Client) }
  let(:source) { described_class.new(client) }
  let(:table) do
    <<~HTML
      <h1>King</h1><table><thead><tr><th>Porcijoje</th></tr></thead><tbody>
      <tr><td>Svoris</td><td>286,2&nbsp;g</td></tr>
      <tr><td>Energija</td><td>678,8 kcal</td></tr><tr><td>Energija</td><td>2 841 kJ</td></tr>
      <tr><td>Riebalai</td><td>38 g</td></tr><tr><td>Angliavandeniai</td><td>51 g</td></tr>
      <tr><td>Baltymai</td><td>30 g</td></tr><tr><td>Druska</td><td>4 g</td></tr></tbody></table>
    HTML
  end

  def stub_page(path, html)
    allow(client).to receive(:get).with(described_class::HOST + path).and_return(Nokogiri::HTML(html))
  end

  it "prefers the standalone portion, excludes combo copies and keeps unpublished values unknown" do
    stub_page("/meniu/", '<a href="/meniu/food/"></a>')
    paths = %w[Komplektai/king food/king food/meal food/drink food/broken]
    stub_page("/meniu/food/", paths.map { |path| %(<a href="/meniu/#{path}/"></a>) }.join)
    stub_page("/meniu/Komplektai/king/", table)
    stub_page("/meniu/food/king/", table + '<img src="/images/optimized/products/king.png">')
    stub_page("/meniu/food/meal/", "<h1>King komplektas</h1>")
    stub_page("/meniu/food/drink/", "<h1>Latė</h1>Nėra maistingumo informacijos")
    stub_page("/meniu/food/broken/", "<h1>Broken</h1>")
    expect(source.read).to contain_exactly(
      include(name: "Burger King · King", calories_per_portion: 678.8, salt_per_portion: 4, package_weight_grams: 286.2,
        image_url: "https://www.burgerking.lt/images/optimized/products/king.png"),
      include(name: "Burger King · Latė", menu_note: /does not publish/))
    expect(source.skipped.one?).to be(true)
  end
end
