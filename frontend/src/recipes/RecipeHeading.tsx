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
      <div className="stack">
        <div className="recipe-title">
          <div>
            {shared && <small>Public recipe</small>}
            <h1>{recipe.name}</h1>
          </div>
          <RecipeFavorite id={recipe.id} name={recipe.name} />
        </div>
        {children}
      </div>
    </div>
  )
}
