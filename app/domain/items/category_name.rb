# frozen_string_literal: true

# Lithuanian grocery names from listings without a department. Specific
# phrases come first so a chocolate ice cream stays in frozen foods.
class Items::CategoryName
  PET_FOOD = /\b(?:ėdalas|šuniuk\p{L}+|kačiuk\p{L}+|šunims|katėms|kramtalai|pedigree|whiskas|dreamies)\b/i

  # Recognize the product before incidental ingredients or serving suggestions.
  PRIMARY = {
    "baby" => /kūdik|vaikuči|vaikams nuo|tyrelė|pieno mišinys|\bhipp\b|dear baby/,
    "plant_based" => /augalin|tofu|veganišk|sojų gėrim|avižų gėrim/,
    "alcohol" => /
      \b(?:nealk|bealkohol|be\ alkoholio|alcohol[ -]free|non[ -]?alcoholic|mocktail)|
      \b(?:alus|vynas|degtinė|viskis|sidras|brendis|džinas|konjakas|tekila|trauktinė|likeris|
      romas|vermutas|šampanas|midus|burbonas|alkoholinis|alaus\ kokteilis|spiritinis\ gėrimas|
      vyno\ gėrimas)\b
    /x,
    "snacks" => /\b(?:saldainiai|šokoladas|sausainiai|vafliai)\b/,
    "dairy" => /
      \b(?:jogurtas|sūris|sūrelis|sūrio\ dešrelės|sūrio\ lazdelės|kefyras|varškė|grietinė|
      grietinėlė|pienas|pasukos|rūgpienis)\b
    /x,
    "meat_fish" => /\b(?:dešrelės|dešra|šoninė|kumpis|filė|mėsos lazdelės|lašiša|silkė|tunas|sardelės|tunai|sardinės|surimio)\b/,
    "bakery" => /\b(?:sumuštinių duona|skrudinamoji duona)\b/
  }.freeze

  PATTERNS = {
    "drinks" => /vanduo|gėrimas|sultys|limonadas|nektaras|gira\b|coca-cola|kombuča|kokteilis|vandens gėrim/,
    "prepared" => /
      sumuštinis|sumuštiniai|suktinukai|\bsriuba\b|mišrain|keptas\ viščiukas|paruošt|salotos\ su|šefai|
      sušiai|sušių|tortas|pyragait|kibin|kebabas
    /x,
    "bakery" => /
      \bduona\b|batonas|bandel|baget|riestain|lavaš|tortilij|kruasan|skrebu|rageli|duonel|
      duoniuk|pyragas|spurga|tartalet|pyragė|pyragaič|šakotis|kūčiuk|duonos|džiūvės|ciabat|
      paplotėl
    /x,
    "snacks" => /
      šokolad|pastilės|trapučiai|želė|klingai|triufel|kąsneliai|karamelė|glaistyt|milka|lazdelės|
      kremu|fruitfunk|sausain|saldain|karamelės|guminuk|trašku|vafl|zefyr|dražė|kreker|batonėli|
      kramtomoji|saldės|ledinuk|spragės|čips|meduol|chalva|užkand|kramtom|marmelad
    /x,
    "pantry" => /
      alyvuog|pasta|paprikos\ milt|paprika\ malta|avinžirn|pupelės|saus[ių]\ pusry|kakava|
      kakavos|miltų|pistacij|granola|sėmenys|saulėgrąž|sūryme|mišiny|milteliai|cukraus|saldva|
      alvo|kotanyi|oetker|malsena|bauck|sauda|dž\.|kviečių|ekol\.\ ryž|kukurūzai|ryžių|konservuot|
      marinuot|alieju|padaž|prieskon|majonez|sultin|dribsni|miltai|makaron|kruop|grikiai|ryžiai|
      riešut|\bkav[ao]|\barbat|džiovint|garsty|actas|uogien|tyrė|kečup|cukru|druska|medus|
      sirupas|sėkl|košė|džem|šokolado\ krem|sviestas\ riešut
    /x,
    "dairy" => /
      desertas|pienas|pieno|jogurt|varšk|grietin|sūri|sūrel|sviest|kefyr|pasukos|kiaušin|lydyt|
      puding|sūrio|rūgpien|margarinas
    /x,
    "meat_fish" => /
      broileri|viščiuk|antis\b|marinate|krūtinėl|sūdyta|mės|jautien|višt|kiaul|veršien|kalakut|
      triuš|antien|dešr|kump|šonin|rūkyt|vytint|žuv|krevet|silk|lašiš|krab|tunas|tuno|skumbr|
      upėtak|menk|karp|jūros\ gėryb|paštet|filė|ikrai|kepsn|šašlyk|farš
    /x,
    "produce" => /
      apple|burokėliai|paprika|papaja|obuoliai|bulvės|bananai|avokad|apelsinai|mandarinai|
      braškės|pomidorai|agurkai|salotos|grybai|kopūst|morkos|svogūnai|vynuogės|špinatai|citrinos|
      kriaušės|paprikos|šilauogės|avietės|ridik|kiviai|riešutiniai\ moliūgai
    /x
  }.freeze

  def self.for(name)
    text = name.to_s.downcase
    return "other" if PET_FOOD.match?(text)
    return "frozen" if text.match?(/plombyr|\b(?:su|už)?šaldyt|\bledai\b|\bledų\b|ša[lr]bet|sorbet|koldūn/)

    product = text.partition(" su ").first
    PRIMARY.each { |slug, pattern| return slug if pattern.match?(product) }
    PATTERNS.each { |slug, pattern| return slug if pattern.match?(text) }
    "other"
  end
end
