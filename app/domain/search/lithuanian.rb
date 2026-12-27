# frozen_string_literal: true

module Search::Lithuanian
  def self.fold(text)
    text.tr("ąčęėįšųūž", "aceeisuuz")
  end

  # Only expand known food nouns. Stripping endings from every token also
  # changes brands and can conflate unrelated words like sultys and sultinys.
  # The first ending in each group is the one used by the listed nouns.
  DECLENSIONS = {
    %w[as o ą ui u e ai ų ams us ais uose] => %w[
      agurkas apelsinas apkepas bananas blynas česnakas desertas
      gėrimas grūdas grybas jogurtas kefyras kokosas kopūstas kremas kukurūzas
      makaronas nektaras padažas persikas pienas plombyras pomidoras pyragas
      riešutas sirupas svogūnas šokoladas tortas tunas užpilas vynas viščiukas
    ],
    %w[a os ą ai oje ų oms as omis ose] => %w[
      arbata avieta aviža citrina dešra druska duona jautiena kava kiauliena
      lašiša mėsa paprika pica salota sėkla sriuba tešla uoga vištiena
    ],
    %w[ė ės ę ei ėje ių ėms es ėmis ėse] => %w[
      alyvuogė braškė bulvė daržovė dešrelė grietinė grietinėlė košė kriaušė
      lazdelė mėlynė morkė pupelė silkė tyrė tyrelė varškė
    ],
    %w[is io į iui iu yje iai ių iams ius iais iuose] => %w[
      avinžirnis batonėlis burokėlis dribsnis kiaušinis kokteilis kumpis prieskonis saldainis
      sausainis skonis sumuštinis sūrelis sūris užkandis
    ],
    %w[ys io į iui iu yje iai ių iams ius iais iuose] => %w[
      mišinys obuolys rinkinys sultinys
    ]
  }.freeze

  # Irregular stems, plural-only foods and other common case changes.
  SPECIAL = [
    %w[avietė avietės aviečių avietėmis avietę avietėse],
    %w[sultys sulčių sultims sultis sultimis sultyse],
    %w[vanduo vandens vandeniui vandenį vandeniu vandenyje],
    %w[vaisius vaisiaus vaisių vaisiui vaisiumi vaisiai vaisiams vaisiais vaisiuose],
    %w[žuvis žuvies žuvį žuvimi žuvų žuvims žuvimis žuvyse],
    %w[aliejus aliejaus aliejų aliejumi aliejuje aliejai],
    %w[medus medaus medų medumi meduje],
    %w[alus alaus alų alumi aluje],
    %w[ledai ledų ledams ledus ledais leduose],
    %w[miltai miltų miltams miltus miltais miltuose],
    %w[ryžiai ryžių ryžiams ryžius ryžiais ryžiuose],
    %w[traškučiai traškučių traškučiams traškučius traškučiais]
  ].freeze

  regular = DECLENSIONS.flat_map do |endings, nouns|
    nouns.map do |noun|
      stem = noun.delete_suffix(endings.first)
      endings.map { |ending| stem + ending }
    end
  end

  # Catalog review uses these forms for suggestions only, never as proof of identity.
  groups = (regular + SPECIAL).map { |group| group.map { |word| fold(word) }.uniq }
  BASE_FORMS = groups.each_with_object({}) do |words, index|
    words.each { |word| index[word] = words.first }
  end.freeze

  # Compile once. The caller looks up only the words in the current query.
  FORMS = groups.each_with_object({}) do |words, index|
    pattern = /\b#{Regexp.union(words)}\b/
    words.each { |word| index[word] = pattern }
  end.freeze
end
