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
  Utensils,
  Baby,
  Leaf,
  Package,
} from "lucide-react"
import type { Categories } from "../ui/CategoryFilter"

export const departments = {
  produce: ["Fruit & vegetables", Apple],
  dairy: ["Dairy & eggs", Milk],
  bakery: ["Bread & bakery", Wheat],
  meat_fish: ["Meat & fish", Fish],
  frozen: ["Frozen foods", Snowflake],
  pantry: ["Pantry", Coffee],
  snacks: ["Sweets & snacks", Candy],
  drinks: ["Drinks", CupSoda],
  alcohol: ["Alcohol & alcohol-free", Wine],
  prepared: ["Prepared foods", Soup],
  restaurants: ["Restaurants", Utensils],
  plant_based: ["Plant-based", Leaf],
  baby: ["Baby food", Baby],
} satisfies Categories

export const foodCategories = {
  ...departments,
  other: ["Other foods", Package],
} satisfies Categories
