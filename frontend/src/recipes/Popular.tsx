import { useRecipeSearch, type RecipeSearchProps } from "./useRecipeSearch"
import { Collections, RecipeCategories } from "./Collections"
import { categoryFrom } from "../ui/CategoryFilter"
import { recipeCategories } from "./categories"
import { RecipeFilters, recipeQuery } from "./RecipeFilters"
import { useEffect, useRef } from "react"
import { Link, useSearchParams, useLocation } from "react-router-dom"
import { useQuery } from "@tanstack/react-query"
import { api, cache, type ApiError, type Page } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Empty, Loading, Button } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { pageNumber, withPage } from "../ui/pageParams"
import { RecipePhoto } from "./RecipePhoto"
import { RecipeFavorite, useRecipeMemberships } from "./RecipeFavorite"
import type { Recipe } from "./model"
import "./recipes.css"

type Ranked = Pick<
  Recipe,
  "id" | "name" | "image_url" | "ingredient_image_urls" | "description"
> & { favorite_count: number }
type Results = { recipes: Ranked[]; pagination: Page }

export function Popular({ setGalleryParams }: RecipeSearchProps) {
  const queryInput = useRecipeSearch(setGalleryParams)
  const { id } = useAccount()
  const [params, update] = useSearchParams()
  const { search, hash } = useLocation()
  const query = recipeQuery(params)
  const filtered = query.size > 0
  query.set("page", String(pageNumber(params)))
  query.set("per_page", "20")
  const path = "public_recipes?" + query
  const result = useQuery<Results, ApiError>({
    queryKey: [id, path],
    queryFn: ({ signal }) => api<Results>(path, { signal }),
    staleTime: 0,
    refetchOnWindowFocus: false,
    refetchOnReconnect: false,
  })
  // Keep the heart under the pointer until the next search, page or visit.
  function updateCount(recipeId: number, saved: boolean) {
    cache.setQueryData<Results>(
      [id, path],
      (current) =>
        current && {
          ...current,
          recipes: current.recipes.map((recipe) =>
            recipe.id === recipeId
              ? { ...recipe, favorite_count: Math.max(0, recipe.favorite_count + (saved ? 1 : -1)) }
              : recipe,
          ),
        },
    )
  }
  const data = result.data
  const check = useRecipeMemberships(data?.recipes ?? [])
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
      <Collections active="popular" />
      <div className="category-layout">
        <RecipeCategories value={categoryFrom(params, recipeCategories)} />
        <div className="stack">
          <RecipeFilters query={queryInput} />
          {queryInput.waiting || result.isPending ? (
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
                    <p>
                      {filtered
                        ? "Try a shorter search or remove a filter."
                        : "Recipes appear here when someone makes them public."}
                    </p>
                  </Empty>
                )}
                <div className="recipe-gallery">
                  {data.recipes.map((recipe) => (
                    <article key={recipe.id} className="recipe-card">
                      <Link
                        id={"recipe-" + recipe.id}
                        className="recipe-link"
                        to={"/public/recipes/" + recipe.id + search}
                        state={{ popular: true }}
                      >
                        <RecipePhoto recipe={recipe} />
                        <h2>{recipe.name}</h2>
                      </Link>
                      <RecipeFavorite
                        id={recipe.id}
                        name={recipe.name}
                        count={recipe.favorite_count}
                        onSaved={updateCount}
                        page={check.data ?? null}
                      />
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
      </div>
    </div>
  )
}
