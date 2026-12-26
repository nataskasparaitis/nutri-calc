# frozen_string_literal: true

# Lithuanian grocery names from listings without a department. Specific
# phrases come first so a chocolate ice cream stays in frozen foods.
class Items::CategoryName
  PATTERNS = {
    "baby" => /kūdiki|vaikuči|vaikams nuo|kūdik|tyrelė|pieno mišinys/,
    "frozen" => /plombyr|nykštukas|šaldyt|\bledai\b|\bledų\b|ša[lr]bet|sorbet|koldūn/,
    "plant_based" => /augalin|tofu|veganišk|sojų gėrim|avižų gėrim/,
    "drinks" => /nealkohol|bealkohol|be alkoholio/,
    "alcohol" => /\b(?:alus|vynas|degtinė|viskis|sidras|brendis|džinas|konjakas|tekila|trauktinė|likeris|romas|vermutas|šampanas|midus|burbonas|alkoholinis|alaus kokteilis)\b/,
    "prepared" => /sumuštin|\bsriuba\b|mišrain|keptas viščiukas|paruošt|salotos su|paruoštas|šefai|sušiai|sušių|tortas|pyragait|kibin|kebabas/,
    "bakery" => /\bduona\b|batonas|bandel|baget|riestain|lavaš|tortilij|kruasan|skrebu|rageli|duonel|duoniuk|pyragas|spurga|tartalet|pyragė|pyragaič|šakotis|kūčiuk|duonos|džiūvės|ciabat|paplotėl/,
    "snacks" => /šokolad|pastilės|trapučiai|želė|klingai|triufel|kąsneliai|karamelė|glaistyt|milka|lazdelės|kremu|fruitfunk|sausain|saldain|karamelės|guminuk|trašku|vafl|zefyr|dražė|kreker|batonėli|kramtomoji|saldės|ledinuk|spragės|čips|meduol|chalva|užkand|kramtom|marmelad/,
    "pantry" => /alyvuog|pasta|paprikos milt|paprika malta|avinžirn|pupelės|saus[ių] pusry|kakava|kakavos|miltų|pistacij|granola|sėmenys|saulėgrąž|sūryme|mišiny|milteliai|cukraus|saldva|alvo|kotanyi|oetker|malsena|bauck|sauda|dž\.|kviečių|ekol\. ryž|kukurūzai|ryžių|konservuot|marinuot|alieju|padaž|prieskon|majonez|sultin|dribsni|miltai|makaron|kruop|grikiai|ryžiai|riešut|\bkav[ao]|\barbat|džiovint|garsty|actas|uogien|tyrė|kečup|cukru|druska|medus|sirupas|sėkl|košė|džem|šokolado krem|sviestas riešut/,
    "dairy" => /desertas|pienas|pieno|jogurt|varšk|grietin|sūri|sūrel|sviest|kefyr|pasukos|kiaušin|lydyt|puding|sūrio|rūgpien|margarinas/,
    "meat_fish" => /broileri|viščiuk|antis\b|marinate|krūtinėl|sūdyta|mės|jautien|višt|kiaul|veršien|kalakut|triuš|antien|dešr|kump|šonin|rūkyt|vytint|žuv|krevet|silk|silki|lašiš|krab|tunas|tuno|skumbr|upėtak|menk|karp|jūros gėryb|paštet|filė|ikrai|kepsn|šašlyk|farš/,
    "produce" => /apple|burokėliai|paprika|papaja|obuoliai|bulvės|bananai|avokad|apelsinai|mandarinai|braškės|pomidorai|agurkai|salotos|grybai|kopūst|morkos|svogūnai|vynuogės|špinatai|citrinos|kriaušės|paprikos|šilauogės|avietės|ridik|kiviai|riešutiniai moliūgai/
  }.freeze

  def self.for(name)
    text = name.to_s.downcase
    return "drinks" if text.match?(/vanduo|gėrimas|sultys|limonadas|nektaras|gira\b|coca-cola|kombuča|kokteilis|vandens gėrim/) && !text.include?("alkoholinis")

    PATTERNS.each { |slug, pattern| return slug if pattern.match?(text) }
    "other"
  end
end
