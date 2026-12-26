import { BookOpen, Heart, TrendingUp } from "lucide-react"
import { Link, useNavigate, useSearchParams } from "react-router-dom"
import { diaryQuery } from "../diary/portion"
import { CategoryFilter } from "../ui/CategoryFilter"
import { Button } from "../ui/controls"
import { withPage } from "../ui/pageParams"
import { recipeCategories } from "./categories"

export function Collections({ active }: { active: "mine" | "favorites" | "popular" }) {
  const [params] = useSearchParams()
  const navigate = useNavigate()
  const context = diaryQuery(params.toString(), params.get("log") === "1")
  function open(favorites: boolean) {
    const next = new URLSearchParams(context)
    if (favorites) next.set("view", "favorites")
    void navigate({ pathname: "/recipes", search: next.toString() })
  }
  return (
    <div className="recipe-collections row wrap" role="group" aria-label="Recipe collections">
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

export function RecipeCategories({ value }: { value?: string }) {
  const [params, update] = useSearchParams()
  function choose(category: string) {
    const next = withPage(params, 1)
    if (category) next.set("category", category)
    else next.delete("category")
    void update(next)
  }
  return <CategoryFilter categories={recipeCategories} value={value} choose={choose} />
}
