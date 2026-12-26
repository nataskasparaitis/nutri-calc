import { useState } from "react"
import { BookOpen, Heart, Plus, TrendingUp } from "lucide-react"
import { Link, useNavigate, useSearchParams } from "react-router-dom"
import { mealName } from "../diary/model"
import { asMeal, diaryQuery } from "../diary/portion"
import { CategoryFilter } from "../ui/CategoryFilter"
import { Button } from "../ui/controls"
import { withPage } from "../ui/pageParams"
import { recipeCategories } from "./categories"
import { RecipeForm } from "./RecipeForm"

type Collection = "mine" | "favorites" | "popular"

export function Collections({ active }: { active: Collection }) {
  const [params] = useSearchParams()
  const logging = params.get("log") === "1"
  const meal = asMeal(params.get("meal"))
  const context = diaryQuery(params.toString(), logging)
  return (
    <>
      <div className="row spread wrap">
        <h1>{logging ? "Choose a recipe" + (meal ? " for " + mealName(meal) : "") : "Recipes"}</h1>
        {!logging && <NewRecipe />}
      </div>
      <CollectionTabs active={active} context={context} />
    </>
  )
}

export function NewRecipe() {
  const [params] = useSearchParams()
  const [creating, create] = useState(false)
  const navigate = useNavigate()
  return (
    <>
      <Button icon={Plus} onClick={() => create(true)}>
        New recipe
      </Button>
      {creating && (
        <RecipeForm
          close={() => create(false)}
          saved={(id) => void navigate("/recipes/" + id + diaryQuery(params.toString()))}
        />
      )}
    </>
  )
}

function CollectionTabs({ active, context }: { active: Collection; context: string }) {
  const navigate = useNavigate()
  function open(favorites: boolean) {
    const next = new URLSearchParams(context)
    if (favorites) next.set("view", "favorites")
    void navigate({ pathname: "/recipes", search: next.toString() })
  }
  return (
    <div className="recipe-collections" role="group" aria-label="Recipe collections">
      <Button
        icon={BookOpen}
        className={active === "mine" ? "soft" : "plain"}
        aria-pressed={active === "mine"}
        onClick={() => open(false)}
      >
        My collection
      </Button>
      <Button
        icon={Heart}
        className={active === "favorites" ? "soft" : "plain"}
        aria-pressed={active === "favorites"}
        onClick={() => open(true)}
      >
        Favorites
      </Button>
      <Link
        className={"btn " + (active === "popular" ? "soft" : "plain")}
        aria-current={active === "popular" ? "page" : undefined}
        to={"/recipes/popular" + context}
      >
        <TrendingUp aria-hidden="true" size={18} />
        Popular recipes
      </Link>
    </div>
  )
}

export function RecipeCategories({ value, available }: { value?: string; available?: string[] }) {
  const categories = available
    ? Object.fromEntries(Object.entries(recipeCategories).filter(([id]) => available.includes(id)))
    : recipeCategories
  const [params, update] = useSearchParams()
  function choose(category: string) {
    const next = withPage(params, 1)
    if (category) next.set("category", category)
    else next.delete("category")
    void update(next)
  }
  return <CategoryFilter categories={categories} value={value} choose={choose} />
}
