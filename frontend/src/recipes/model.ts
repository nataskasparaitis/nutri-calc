import type { RecipeImages } from "./RecipePhoto"
export type Recipe = RecipeImages & {
  id: number
  user_id: number
  name: string
  description?: string | null
  visibility: "private" | "public"
}
export const recipesPath = (user: number) => "users/" + user + "/recipes"
