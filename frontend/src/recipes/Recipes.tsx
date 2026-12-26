import { useState, type SubmitEvent } from "react"
import { Link, useLocation, useNavigate, useSearchParams } from "react-router-dom"
import { mealName } from "../diary/model"
import { asMeal, diaryQuery } from "../diary/portion"
import { pageNumber, withPage } from "../ui/pageParams"
import { Collections, RecipeCategories } from "./Collections"
import { categoryFrom } from "../ui/CategoryFilter"
import { recipeCategories } from "./categories"
import { ImagePlus, Pencil, Plus } from "lucide-react"
import { cache, useRead, useWrite, type Page } from "../api/client"
import { externalImage } from "../api/external"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Button, Dialog, Empty, Field, Loading } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { RecipeForm } from "./RecipeForm"
import { type Recipe, recipesPath } from "./model"
import { RecipePhoto } from "./RecipePhoto"
import "./recipes.css"

type Results = ({ recipes: Recipe[] } | { favorite_recipes: { id: number; recipe: Recipe }[] }) & {
  pagination: Page
}

function PhotoEditor({ recipe, close }: { recipe: Recipe; close: () => void }) {
  const user = useAccount()
  const original = recipe.image_url ?? ""
  const [url, setUrl] = useState(original)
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
        <strong>{recipe.name}</strong>
        <Field
          label="Image URL (optional)"
          type="url"
          maxLength={2048}
          value={url}
          disabled={request.isPending}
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

export function Recipes() {
  const user = useAccount()
  const [params, setParams] = useSearchParams()
  const page = pageNumber(params)
  const category = categoryFrom(params, recipeCategories)
  const [editing, setEditing] = useState<Recipe>()
  const navigate = useNavigate()
  const { search } = useLocation()
  const [creating, create] = useState(false)
  const logging = params.get("log") === "1"
  const meal = asMeal(params.get("meal"))
  const favorites = params.get("view") === "favorites"
  const path = favorites ? "users/" + user.id + "/favorite_recipes" : recipesPath(user.id)
  const query = new URLSearchParams({ page: String(page) })
  if (category) query.set("category", category)
  const results = useRead<Results>(user.id, path + "?" + query)
  const recipes = results.data
    ? "recipes" in results.data
      ? results.data.recipes
      : results.data.favorite_recipes.map((f) => f.recipe)
    : []
  return (
    <div className="stack">
      <div className="row spread wrap">
        <h1>
          {logging ? "Choose a recipe" + (meal ? " for " + mealName(meal) : "") : "My recipes"}
        </h1>
        {(!logging || (results.data && !recipes.length && !favorites)) && (
          <Button className={logging ? "soft" : ""} icon={Plus} onClick={() => create(true)}>
            New recipe
          </Button>
        )}
      </div>
      <Collections active={favorites ? "favorites" : "mine"} />
      {creating && (
        <RecipeForm
          close={() => create(false)}
          saved={(id) =>
            void navigate(
              "/recipes/" + id + (params.get("log") === "1" ? diaryQuery(search) : search),
            )
          }
        />
      )}

      <div className="category-layout">
        <RecipeCategories value={category} />
        <div className="stack">
          {results.isPending && <Loading>Loading recipes…</Loading>}
          <Failure error={results.error} retry={results.refetch} />
          {results.data && (
            <>
              {results.data.pagination.total_entries === 0 && (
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
                        ? "Open a recipe and choose Favorite to save it here."
                        : "Start a recipe, then add ingredients and a photo."}
                  </p>
                </Empty>
              )}
              <div className={logging ? "recipe-gallery choose-recipe" : "recipe-gallery"}>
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
