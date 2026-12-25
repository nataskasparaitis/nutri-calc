import { diaryQuery } from "../diary/portion"
import { ChefHat } from "lucide-react"
import { RecipeFilters, recipeQuery } from "./RecipeFilters"
import { useEffect, useRef } from "react"
import { Link, useSearchParams, useLocation } from "react-router-dom"
import { useRead, type Page } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Empty, Loading, Button } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { pageNumber, withPage } from "../ui/pageParams"
import { RecipePhoto } from "./RecipePhoto"
import { RecipeFavorite } from "./RecipeFavorite"
import type { Recipe } from "./model"
import "./recipes.css"

type Ranked = Pick<
  Recipe,
  "id" | "name" | "image_url" | "ingredient_image_urls" | "description"
> & { favorite_count: number }
type Results = { recipes: Ranked[]; pagination: Page }

export function Popular() {
  const { id } = useAccount()
  const [params, update] = useSearchParams()
  const { search, hash } = useLocation()
  const query = recipeQuery(params)
  query.set("page", String(pageNumber(params)))
  query.set("per_page", "20")
  const result = useRead<Results>(id, "public_recipes?" + query, true, 0)
  const data = result.data
  const ids = data?.recipes.map((r) => r.id).join(",")
  const check = useRead<{ memberships: Record<number, number> }>(
    id,
    "users/" + id + "/favorite_recipes/membership?recipe_ids=" + ids,
    !!ids,
  )
  const focused = useRef("")
  useEffect(() => {
    if (!data || !hash || focused.current === hash || result.isFetching) return
    const link = document.getElementById(hash.slice(1))
    if (link) {
      focused.current = hash
      link.focus()
      link.scrollIntoView({ block: "center" })
    }
  }, [data, hash, result.isFetching])
  return (
    <div className="stack">
      <div className="row wrap spread">
        <h1>Popular recipes</h1>
        <Link className="icon-link" to={"/recipes" + diaryQuery(search, params.get("log") === "1")}>
          <ChefHat aria-hidden="true" size={18} />
          My recipes
        </Link>
      </div>
      <p className="muted">Public recipes ranked by the number of people who saved them.</p>
      <RecipeFilters key={params.get("search") ?? ""} />
      {result.isPending ? (
        <Loading />
      ) : result.error ? (
        <Failure error={result.error} retry={result.refetch} />
      ) : (
        data && (
          <>
            {check.error && (
              <Button className="plain" onClick={() => void check.refetch()}>
                Retry favorite status
              </Button>
            )}
            {!data.recipes.length && (
              <Empty title="No public recipes found">
                <p>Try a shorter search or remove a filter.</p>
              </Empty>
            )}
            <div className="popular-grid">
              {data.recipes.map((recipe) => (
                <article key={recipe.id} className="card">
                  <Link
                    id={"recipe-" + recipe.id}
                    className="recipe-link"
                    to={"/public/recipes/" + recipe.id + search}
                    state={{ popular: true }}
                  >
                    <RecipePhoto recipe={recipe} />
                    <h2>{recipe.name}</h2>
                  </Link>
                  <div className="row wrap spread">
                    <small>
                      {recipe.favorite_count}{" "}
                      {recipe.favorite_count === 1 ? "favorite" : "favorites"}
                    </small>
                    <RecipeFavorite id={recipe.id} page={check.data ?? null} />
                  </div>
                </article>
              ))}
            </div>
            <Pager
              page={data.pagination}
              select={(n) => {
                void update(withPage(params, n))
                window.scrollTo(0, 0)
              }}
            />
          </>
        )
      )}
    </div>
  )
}
