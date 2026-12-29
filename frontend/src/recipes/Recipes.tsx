import { useState, type SubmitEvent } from "react"
import { Link, Navigate, useLocation, useSearchParams } from "react-router-dom"
import { diaryQuery } from "../diary/portion"
import { pageNumber, withPage } from "../ui/pageParams"
import { RecipeSearch } from "./RecipeSearch"
import { useRecipeSearch, type RecipeSearchProps } from "./useRecipeSearch"
import { Collections, NewRecipe, RecipeCategories } from "./Collections"
import { categoryFrom } from "../ui/CategoryFilter"
import { recipeCategories } from "./categories"
import { ImagePlus, Pencil } from "lucide-react"
import { cache, useRead, useWrite, type Page } from "../api/client"
import { externalImage } from "../api/external"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Button, Dialog, Empty, Field, Loading } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { type Recipe, recipesPath } from "./model"
import { RecipeFavorite, useRecipeMemberships } from "./RecipeFavorite"
import { RecipePhoto } from "./RecipePhoto"
import "./recipes.css"

type Results = ({ recipes: Recipe[] } | { favorite_recipes: { id: number; recipe: Recipe }[] }) & {
  available_categories: string[]
  pagination: Page
}

function PhotoEditor({ recipe, close }: { recipe: Recipe; close: () => void }) {
  const user = useAccount()
  const original = recipe.image_url ?? ""
  const [url, setUrl] = useState(original)
  const [preview, setPreview] = useState(original)
  const [invalid, setInvalid] = useState(false)
  const request = useWrite<{ recipe: Recipe }>(
    "users/" + user.id + "/recipes/" + recipe.id,
    "PATCH",
    () => {
      void cache.invalidateQueries({ queryKey: [user.id] })
      close()
    },
  )
  function submit(event: SubmitEvent<HTMLFormElement>) {
    event.preventDefault()
    if (request.isPending) return
    const value = url.trim()
    if (value && !externalImage(value)) {
      setInvalid(true)
      return
    }
    request.mutate({ image_url: value || null })
  }
  return (
    <Dialog
      title="Recipe photo"
      close={() => {
        if (!request.isPending) close()
      }}
    >
      <form className="stack photo-editor" noValidate onSubmit={submit}>
        <div className="row">
          <RecipePhoto recipe={{ ...recipe, image_url: preview }} size="medium" />
          <strong>{recipe.name}</strong>
        </div>
        <Field
          label="Image URL (optional)"
          type="url"
          maxLength={2048}
          value={url}
          disabled={request.isPending}
          onBlur={() => setPreview(url.trim())}
          onChange={(event) => {
            setUrl(event.target.value)
            setInvalid(false)
            request.reset()
          }}
          error={
            invalid
              ? "Use an HTTPS image address without a username or password."
              : request.error?.field("image_url")
          }
          hint="Leave blank to use up to four ingredient photos, starting with the heaviest ingredients."
        />
        <Failure error={request.error} />
        <div className="row spread wrap">
          <Button type="submit" disabled={url.trim() === original || request.isPending}>
            {request.isPending ? "Saving…" : "Save photo"}
          </Button>
          {url && (
            <Button
              className="plain"
              disabled={request.isPending}
              onClick={() => {
                setUrl("")
                setPreview("")
                setInvalid(false)
                request.reset()
              }}
            >
              Clear URL
            </Button>
          )}
        </div>
      </form>
    </Dialog>
  )
}

export function Recipes({ setGalleryParams }: RecipeSearchProps) {
  const queryInput = useRecipeSearch(setGalleryParams)
  const user = useAccount()
  const [params, setParams] = useSearchParams()
  const page = pageNumber(params)
  const category = categoryFrom(params, recipeCategories)
  const [editing, setEditing] = useState<Recipe>()
  const { search } = useLocation()
  const logging = params.get("log") === "1"
  const favorites = params.get("view") === "favorites"
  const path = favorites ? "users/" + user.id + "/favorite_recipes" : recipesPath(user.id)
  const query = new URLSearchParams({ page: String(page) })
  if (category) query.set("category", category)
  const term = params.get("search")?.trim() ?? ""
  if (term) query.set("search", term)
  const results = useRead<Results>(user.id, path + "?" + query)
  const own = results.data && "recipes" in results.data ? results.data.recipes : []
  const saved =
    results.data && "favorite_recipes" in results.data ? results.data.favorite_recipes : undefined
  const check = useRecipeMemberships(logging ? [] : own)
  const matches = saved
    ? { memberships: Object.fromEntries(saved.map((f) => [f.recipe.id, f.id])) }
    : check.data
  const available = results.data?.available_categories
  // A bookmark can outlive the last recipe in its category.
  if (category && available && !available.includes(category)) {
    const next = withPage(params, 1)
    next.delete("category")
    return <Navigate to={{ search: next.toString() }} replace />
  }
  const recipes = saved?.map((f) => f.recipe) ?? own
  return (
    <div className="stack">
      <Collections active={favorites ? "favorites" : "mine"} />
      <div className="category-layout">
        <RecipeCategories value={category} available={available ?? []} />
        <div className="stack">
          <RecipeSearch query={queryInput} />
          {(queryInput.waiting || results.isPending) && <Loading>Loading recipes…</Loading>}
          {!queryInput.waiting && <Failure error={results.error} retry={results.refetch} />}
          {check.error && !favorites && !logging && (
            <Button className="plain" onClick={() => void check.refetch()}>
              Retry favorite status
            </Button>
          )}
          {!queryInput.waiting && results.data && (
            <>
              {results.data.pagination.total_entries === 0 && term && (
                <Empty title="No recipes found">
                  <p>Try a shorter search or clear it to see the collection.</p>
                </Empty>
              )}
              {results.data.pagination.total_entries === 0 && !term && (
                <Empty
                  title={
                    category
                      ? "No recipes in this category"
                      : favorites
                        ? "No favorite recipes yet"
                        : "No recipes yet"
                  }
                >
                  <p>
                    {category
                      ? "Choose another category or select Everything."
                      : favorites
                        ? "Tap the heart on a recipe to save it here."
                        : "Start a recipe, then add ingredients and a photo."}
                  </p>
                  {logging && !favorites && !category && <NewRecipe />}
                </Empty>
              )}
              <div className="recipe-gallery">
                {recipes.map((recipe) => (
                  <article key={recipe.id} className="recipe-card">
                    <Link
                      className="recipe-link"
                      to={
                        (recipe.user_id === user.id ? "/recipes/" : "/public/recipes/") +
                        recipe.id +
                        search
                      }
                    >
                      <RecipePhoto recipe={recipe} />
                      <h2>{recipe.name}</h2>
                    </Link>
                    {!logging && (
                      <RecipeFavorite id={recipe.id} name={recipe.name} page={matches ?? null} />
                    )}
                    {!logging && recipe.user_id === user.id && (
                      <Button
                        className={recipe.image_url ? "edit-photo" : "soft"}
                        icon={recipe.image_url ? Pencil : ImagePlus}
                        aria-label={
                          (recipe.image_url ? "Edit photo" : "Add photo") + " for " + recipe.name
                        }
                        onClick={() => setEditing(recipe)}
                      >
                        {recipe.image_url ? "Edit photo" : "Add photo"}
                      </Button>
                    )}
                  </article>
                ))}
              </div>
              {logging && (
                <Link className="icon-link" to={"/recipes" + diaryQuery(search)}>
                  Manage my recipes
                </Link>
              )}
              <Pager
                page={results.data.pagination}
                select={(value) => {
                  void setParams(withPage(params, value))
                  window.scrollTo(0, 0)
                }}
              />
            </>
          )}
        </div>
      </div>
      {editing && <PhotoEditor recipe={editing} close={() => setEditing(undefined)} />}
    </div>
  )
}
