import {
  Apple,
  Milk,
  Wheat,
  Fish,
  Snowflake,
  Coffee,
  Candy,
  CupSoda,
  Wine,
  Soup,
  Baby,
  Leaf,
  Package,
} from "lucide-react"
import type { Categories } from "../ui/CategoryFilter"

export const foodCategories = {
  produce: ["Fruit & vegetables", Apple],
  dairy: ["Dairy & eggs", Milk],
  bakery: ["Bread & bakery", Wheat],
  meat_fish: ["Meat & fish", Fish],
  frozen: ["Frozen foods", Snowflake],
  pantry: ["Pantry", Coffee],
  snacks: ["Sweets & snacks", Candy],
  drinks: ["Drinks", CupSoda],
  alcohol: ["Alcoholic drinks", Wine],
  prepared: ["Prepared foods", Soup],
  plant_based: ["Plant-based", Leaf],
  baby: ["Baby food", Baby],
  other: ["Other foods", Package],
} satisfies Categories
