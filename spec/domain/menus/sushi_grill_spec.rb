# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::SushiGrill do
  it "uses serving calories rather than per-piece calories and keeps similar rolls distinct" do
    client = instance_double(Retail::Client)
    dish = <<~HTML
      <li class="it" id="it-1"><h3><i>1</i>Su tunu</h3><img src="/img/t/1.webp">
      <div class="nk"><b>≈ 470</b><em>≈ 265 g</em></div><div class="mleg">
      <div>Baltymai17 g</div><div>Riebalai22 g</div><div>Angliavandeniai51 g</div></div>
      <span>≈ 60 kcal / vnt.</span></li>
    HTML
    second = dish.sub("it-1", "it-2").sub("/img/", "/other/")
    menu = "<section><h2>Hot</h2>#{dish}</section>#{second}<li class='it' id='it-3'></li>"
    allow(client).to receive(:get).with(described_class::INDEX).and_return(Nokogiri::HTML(menu))
    source = described_class.new(client)
    expect(source.read).to contain_exactly(
      include(name: /Hot · Su tunu/, calories_per_portion: 470, package_weight_grams: 265, protein_per_portion: 17,
        salt_per_portion: nil, image_url: %r{/img/t/1}, nutrition_source: include("estimated" => true)),
      include(name: /Ringaudai · Su tunu/, image_url: nil))
    expect(source.skipped.one?).to be(true)
  end
end
