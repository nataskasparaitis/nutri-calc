require "rails_helper"

RSpec.describe Search::Lithuanian do
  it "keeps every noun in the correct declension and every form within the SQL candidate filter" do
    described_class::DECLENSIONS.each do |endings, nouns|
      expect(nouns).to all(end_with(endings.first))
    end

    described_class::FORMS.group_by { |_, pattern| pattern }.each_value do |entries|
      words = entries.map(&:first)
      # Search::Phrase first narrows the SQL query by fragments. New forms
      # must share the leading fragment or be handled in that filter too.
      words.each do |word|
        next if word.length < 4

        prefix = word.first([ word.size / 2, 3 ].min)
        expect(words).to all(start_with(prefix))
      end
    end
  end

  it "finds common food cases in either direction and keeps unrelated words separate" do
    [
      %w[obuolys obuoliais], %w[sultys sulčių], %w[vištiena vištienos],
      %w[sūris sūrio], %w[bulvės bulvių], %w[žuvis žuvies], %w[vanduo vandens],
      %w[kiaušiniai kiaušinių], %w[ryžiai ryžiais], %w[pienas pieno]
    ].each do |noun, form|
      expect(Search::Phrase.new(noun).rank(form)).to eq(25)
      expect(Search::Phrase.new(form).rank(noun)).to eq(25)
    end

    expect(Search::Phrase.new("sultys").rank("Vištienos sultinys")).to be_nil
    expect(Search::Phrase.new("sultys").rank("Sulčiaspaudė")).to be_nil
    expect(Search::Phrase.new("sultys cid").rank("Sulčių gėrimas CIDO")).to eq(30)
  end
end
