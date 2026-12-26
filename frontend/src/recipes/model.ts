import type { RecipeImages } from "./RecipePhoto"
export type Recipe = RecipeImages & {
  id: number
  user_id: number
  name: string
  category?: string
  serving_name?: string
  serving_grams?: number
  cooked_weight_grams?: number
  description?: string | null
  visibility: "private" | "public"
}
export const recipesPath = (user: number) => "users/" + user + "/recipes"
