# frozen_string_literal: true

namespace :menus do
  desc "Preview a Lithuanian menu. Use APPLY=1 to publish its portions"
  task :import, [ :source ] => :environment do |_, args|
    sources = {
      "hesburger" => Menus::Hesburger,
      "burger_king" => Menus::BurgerKing,
      "kfc" => Menus::Kfc,
      "hesekebab" => Menus::Hesekebab,
      "caffeine" => Menus::Caffeine,
      "crustum" => Menus::Crustum,
      "subway" => Menus::Subway,
      "ali" => Menus::Ali,
      "mon_ami" => Menus::MonAmi,
      "zen_bowl" => Menus::ZenBowl,
      "sushi_grill" => Menus::SushiGrill,
      "picomatas" => Menus::Picomatas,
      "dodo" => Menus::Dodo,
      "fresh_post" => Menus::FreshPost,
      "birzu_duona" => Menus::BirzuDuona
    }
    source = sources.fetch(args[:source]) { abort "Choose one of #{sources.keys.join(', ')}" }
    puts JSON.pretty_generate(Menus::Import.new(source.new, apply: ENV["APPLY"] == "1").call)
  end
end
