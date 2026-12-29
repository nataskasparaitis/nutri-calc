import type { ReactNode } from "react"
import { RecipeFavorite } from "./RecipeFavorite"
import { RecipePhoto, type RecipeImages } from "./RecipePhoto"
import "./recipes.css"

type Props = {
  recipe: RecipeImages & { id: number; name: string }
  shared?: boolean
  children: ReactNode
}

export function RecipeHeading({ recipe, shared, children }: Props) {
  return (
    <div className="recipe-heading">
      <RecipePhoto recipe={recipe} size="hero" />
      <div className="recipe-title">
        {shared && <small>Public recipe</small>}
        <h1>{recipe.name}</h1>
      </div>
      <RecipeFavorite id={recipe.id} name={recipe.name} />
      {children}
    </div>
  )
}
