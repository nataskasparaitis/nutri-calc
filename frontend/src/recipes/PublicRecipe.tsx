import { Copy, ArrowLeft } from "lucide-react"
import { useContext, useState } from "react"
import { Link, useLocation, useNavigate, useParams } from "react-router-dom"
import { Account } from "../auth/session"
import { useRead } from "../api/client"
import { Failure } from "../api/Failure"
import { RecipeForm } from "./RecipeForm"
import { diaryQuery } from "../diary/portion"
import { Button, Empty, Loading } from "../ui/controls"
import { RecipePhoto } from "./RecipePhoto"
import { FoodPhoto } from "../foods/FoodPhoto"
import { LabelValues } from "../foods/Preview"
import { EstimateSource } from "../foods/EstimateSource"
import { missing, type Nutrition } from "../diary/model"
import { RecipeFavorite } from "./RecipeFavorite"
import type { Recipe } from "./model"
import "./recipes.css"

type Shared = Omit<Recipe, "user_id" | "visibility"> & {
  ingredients: {
    item_id: number
    image_url?: string
    name: string
    grams?: number
    millilitres?: number
    estimate?: import("../foods/food").Food["nutrition_estimate"]
  }[]
  total: Nutrition
  weight_grams: number | null
}

export function PublicRecipe() {
  const { id } = useParams()
  const navigate = useNavigate()
  const [copy, setCopy] = useState(false)
  const { search, state } = useLocation()
  const user = useContext(Account)
  const valid = /^[1-9]\d*$/.test(id ?? "") && Number.isSafeInteger(Number(id))
  const result = useRead<{ recipe: Shared }>(user?.id ?? 0, "public_recipes/" + id, valid, 0)
  const recipe = result.data?.recipe
  return (
    <article className="narrow stack">
      {user &&
        (state?.popular ? (
          <Link className="icon-link" to={"/recipes/popular" + search + "#recipe-" + id}>
            <ArrowLeft aria-hidden="true" size={18} />
            Back to popular recipes
          </Link>
        ) : (
          <Link className="icon-link" to={"/recipes" + search}>
            <ArrowLeft aria-hidden="true" size={18} />
            Back to recipes
          </Link>
        ))}
      {!valid || result.error?.status === 404 ? (
        <Empty title="Recipe unavailable">This recipe may be private or no longer available.</Empty>
      ) : result.error ? (
        <Failure error={result.error} retry={result.refetch} />
      ) : !recipe || result.isFetching ? (
        <Loading />
      ) : (
        <>
          <section className="card stack">
            <div className="row wrap spread">
              <div>
                <small>Public recipe</small>
                <h1>{recipe.name}</h1>
              </div>
              <RecipeFavorite id={recipe.id} name={recipe.name} />
            </div>
            {user && recipe.ingredients.length > 0 && (
              <>
                <small>
                  Save a private copy to log portions without changing the shared recipe.
                </small>
                <Button icon={Copy} onClick={() => setCopy(true)}>
                  Copy privately and log
                </Button>
              </>
            )}
            {user && copy && (
              <RecipeForm
                copy="public"
                recipe={recipe}
                close={() => setCopy(false)}
                saved={(id) => void navigate("/recipes/" + id + diaryQuery(search, true))}
              />
            )}
            {(recipe.image_url || !!recipe.ingredient_image_urls?.length) && (
              <div className="shared-cover">
                <RecipePhoto recipe={recipe} />
              </div>
            )}
            {recipe.description && <p className="recipe-description">{recipe.description}</p>}
            {recipe.serving_grams && (
              <p>
                1 {recipe.serving_name} · {recipe.serving_grams} g
              </p>
            )}
          </section>
          <section className="card stack">
            <h2>Ingredients</h2>
            {recipe.ingredients.length ? (
              recipe.ingredients.map((line) => (
                <Link
                  key={line.item_id}
                  className="row shared-ingredient"
                  to={"/foods/" + line.item_id + diaryQuery(search)}
                  state={{
                    owner: user?.id,
                    origin: { kind: "shared", id: recipe.id, search, popular: !!state?.popular },
                  }}
                >
                  <FoodPhoto size="diary" source={line.image_url} />
                  <strong>{line.name}</strong>
                  <span>
                    {line.millilitres != null ? line.millilitres + " ml" : line.grams + " g"}
                  </span>
                </Link>
              ))
            ) : (
              <p>No ingredients listed.</p>
            )}
          </section>
          <section className="card stack">
            <h2>Whole recipe{recipe.weight_grams != null && " · " + recipe.weight_grams + " g"}</h2>
            {missing(recipe.total) && <p className="missing">Missing {missing(recipe.total)}</p>}
            <LabelValues values={recipe.total} />
            {recipe.ingredients.map(
              (line) =>
                line.estimate && <EstimateSource key={line.item_id} source={line.estimate} />,
            )}
          </section>
        </>
      )}
    </article>
  )
}
