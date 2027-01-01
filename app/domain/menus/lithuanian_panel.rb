# frozen_string_literal: true

module Menus::LithuanianPanel
  private

  # Match named nutrients, never the nearby saturated fat or sugar subrows.
  def parse_panel(text)
    {
      calories_per_portion: number(text[/([\d.,]+)\s*kcal/i, 1]),
      protein_per_portion: number(text[/\bbaltym(?:ai|ų)\s*[:–-]?\s*([\d.,]+)\s*g/i, 1]),
      carbohydrate_per_portion: number(text[/\bangliavandeni(?:ai|ų)\s*[:–-]?\s*([\d.,]+)\s*g/i, 1]),
      fat_per_portion: number(text[/\briebal(?:ai|ų)\s*[:–-]?\s*([\d.,]+)\s*g/i, 1]),
      salt_per_portion: number(text[/\bdrusk(?:a|os)\s*[:–-]?\s*([\d.,]+)\s*g/i, 1])
    }
  end
end
