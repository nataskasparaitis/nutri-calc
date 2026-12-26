import {
  Sunrise,
  Utensils,
  Soup,
  Salad,
  CookingPot,
  Apple,
  CakeSlice,
  Wheat,
  CupSoda,
  Droplet,
} from "lucide-react"
import type { Categories } from "../ui/CategoryFilter"

export const recipeCategories = {
  breakfast: ["Breakfast", Sunrise],
  main: ["Main dish", Utensils],
  soup: ["Soup", Soup],
  salad: ["Salad", Salad],
  side: ["Side dish", CookingPot],
  snack: ["Snack", Apple],
  dessert: ["Dessert", CakeSlice],
  baking: ["Baking", Wheat],
  drink: ["Drink", CupSoda],
  sauce: ["Sauce & dip", Droplet],
} satisfies Categories
