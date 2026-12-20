require "rails_helper"

RSpec.describe Paginate do
  let!(:items) { create_list(:item, 5) }
  let(:scope) { Item.order(:id) }

  def paginate(page: nil, per_page: nil, scope: self.scope)
    described_class.for(scope: scope, page: page, per_page: per_page)
  end

  def ids_on(page:, per_page:)
    paginate(page: page, per_page: per_page)[:records].map(&:id)
  end

  context "when page and per_page are given" do
    subject(:result) { paginate(page: 2, per_page: 2) }

    it "returns the records of that page" do
      expect(result[:records]).to eq(items[2..3])
    end

    it "returns where that page is" do
      expect(result[:pagination]).to eq(current_page: 2, total_pages: 3, total_entries: 5, per_page: 2)
    end
  end

  it "returns the leftover records on the last page" do
    expect(ids_on(page: 3, per_page: 2)).to eq([ items[4].id ])
  end

  it "returns every record exactly once across all pages" do
    all_ids = (1..3).flat_map { |page| ids_on(page: page, per_page: 2) }
    expect(all_ids).to eq(items.map(&:id))
  end

  it "accepts page and per_page as text, like from a URL" do
    expect(paginate(page: "2", per_page: "2")[:records]).to eq(items[2..3])
  end

  context "when page and per_page are not given" do
    subject(:result) { paginate }

    it "returns the first page with the default size" do
      expect(result[:records]).to eq(items)
      expect(result[:records].limit_value).to eq(Paginate::DEFAULT_PER_PAGE)
      expect(result[:pagination])
        .to eq(current_page: 1, total_pages: 1, total_entries: 5, per_page: Paginate::DEFAULT_PER_PAGE)
    end
  end

  [ 0, -3, "abc" ].each do |page|
    it "uses the first page when page is #{page.inspect}" do
      result = paginate(page: page, per_page: 2)
      expect(result[:records]).to eq(items[0..1])
      expect(result[:pagination][:current_page]).to eq(1)
    end
  end

  [ 0, -5, "abc" ].each do |per_page|
    it "uses the default size when per_page is #{per_page.inspect}" do
      result = paginate(per_page: per_page)
      expect(result[:records].limit_value).to eq(Paginate::DEFAULT_PER_PAGE)
      expect(result[:pagination][:per_page]).to eq(Paginate::DEFAULT_PER_PAGE)
    end
  end

  it "never returns more than the maximum per page" do
    result = paginate(per_page: Paginate::MAX_PER_PAGE + 1)
    expect(result[:records].limit_value).to eq(Paginate::MAX_PER_PAGE)
    expect(result[:pagination][:per_page]).to eq(Paginate::MAX_PER_PAGE)
  end

  it "allows exactly the maximum per page" do
    expect(paginate(per_page: Paginate::MAX_PER_PAGE)[:pagination][:per_page]).to eq(Paginate::MAX_PER_PAGE)
  end

  it "uses defaults for booleans and never sends an overflowing offset to MySQL" do
    expect(paginate(page: true, per_page: false)[:pagination]).to include(current_page: 1, per_page: 20)
    expect(ids_on(page: "9" * 100, per_page: 100)).to be_empty
  end

  it "rounds total_pages up" do
    expect(paginate(per_page: 4)[:pagination]).to include(total_pages: 2, total_entries: 5)
  end

  it "returns no records for a page past the end, but keeps the page asked for" do
    result = paginate(page: 99, per_page: 2)
    expect(result[:records]).to be_empty
    expect(result[:pagination]).to eq(current_page: 99, total_pages: 3, total_entries: 5, per_page: 2)
  end

  it "returns zero pages when there is nothing to show" do
    result = paginate(scope: Item.none)
    expect(result[:records]).to be_empty
    expect(result[:pagination])
      .to eq(current_page: 1, total_pages: 0, total_entries: 0, per_page: Paginate::DEFAULT_PER_PAGE)
  end

  it "keeps the scope's filters, in the records and in the count" do
    items.first.update!(deleted_at: Time.current)
    result = paginate(scope: Item.active.order(:id))
    expect(result[:records]).to eq(items[1..])
    expect(result[:pagination][:total_entries]).to eq(4)
  end
end
