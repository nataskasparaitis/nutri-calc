# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::Picomatas do
  let(:client) { instance_double(Retail::Client) }

  it "reads only active pizzas and maps fat, carbs and salt independently" do
    html = <<~HTML
      <script>const PIZZAS=[
      {id:'bbq',lt:'BBQ',kcal:219,p:11.3,c:19.8,s:4,f:10.4,sf:2.4,salt:1.18,tag:{lt:'Nauja'}},
      {id:'other',noPhoto:true,lt:'Other'},
      {id:'seasonal',off:true,lt:'Seasonal'}];const label='100 g produkto.';</script>
    HTML
    expect(client).to receive(:get).with(described_class::INDEX).and_return(Nokogiri::HTML(html))
    expect(described_class.new(client).read).to contain_exactly(
      include(name: /BBQ/, calories_per_100g: 219, fat_per_100g: 10.4, salt_per_100g: 1.18, image_url: /bbq.webp/),
      include(name: /Other/, image_url: nil, menu_note: /omits/))
  end

  it "stops if nutrition units change" do
    allow(client).to receive(:get).and_return(Nokogiri::HTML("<script>const PIZZAS=[];</script>"))
    expect { described_class.new(client).read }.to raise_error("Missing 100 g basis")
  end
end
