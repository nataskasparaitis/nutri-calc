import { categoryFrom } from "../ui/CategoryFilter"
import { recipeCategories } from "./categories"
import { NutritionFilters, limits } from "./NutritionFilters"
import { useState } from "react"
import { useSearchParams } from "react-router-dom"
import { X, Search, Plus, FilterX } from "lucide-react"
import { cache, useRead } from "../api/client"
import { useAccount } from "../auth/session"
import { SearchList } from "../foods/FoodPicker"
import type { Food } from "../foods/food"
import { Button, Dialog, Field } from "../ui/controls"
import { diaryQuery } from "../diary/portion"
import { withPage } from "../ui/pageParams"

function IngredientChip({ id, remove }: { id: string; remove: () => void }) {
  const user = useAccount()
  const item = useRead<{ item: Food }>(user.id, "items/" + id)
  const name = item.data?.item.name ?? "Ingredient " + id
  return (
    <Button className="soft" aria-label={"Remove " + name} onClick={remove}>
      {name}
      <X size={16} />
    </Button>
  )
}

export function RecipeFilters() {
  const user = useAccount()
  const [params, update] = useSearchParams()
  const ids = ingredients(params)
  const context = new URLSearchParams(diaryQuery(params.toString(), params.get("log") === "1"))
  const [picking, setPicker] = useState(false)
  const [term, set] = useState(params.get("search") ?? "")
  function apply(nextIds: string[], bounds = limits(params).clean) {
    const next = withPage(bounds ?? new URLSearchParams(), 1)
    if (term.trim()) next.set("search", term.trim())
    else next.delete("search")
    if (nextIds.length) next.set("item_ids", nextIds.join(","))
    else next.delete("item_ids")
    const category = categoryFrom(params, recipeCategories)
    if (category) next.set("category", category)
    context.forEach((value, key) => next.set(key, value))
    void update(next)
  }
  return (
    <div className="stack">
      <form
        className="row wrap filter-form"
        onSubmit={(e) => {
          e.preventDefault()
          apply(ids)
        }}
      >
        <Field
          label="Name or description"
          type="search"
          value={term}
          maxLength={191}
          onChange={(e) => set(e.target.value)}
        />
        <Button icon={Search} type="submit">
          Search
        </Button>
        <Button
          icon={Plus}
          className="soft"
          onClick={() => setPicker(true)}
          disabled={ids.length >= 50}
        >
          Must include…
        </Button>
      </form>
      <div className="row wrap">
        <NutritionFilters params={params} apply={(next) => apply(ids, next)} />
      </div>
      {!!ids.length && (
        <div className="row wrap">
          <strong>Required ingredients</strong>
          {ids.map((id) => (
            <IngredientChip key={id} id={id} remove={() => apply(ids.filter((n) => n !== id))} />
          ))}
        </div>
      )}
      {recipeQuery(params).size > 0 && (
        <div>
          <Button
            icon={FilterX}
            className="plain"
            onClick={() => {
              set("")
              void update(context)
            }}
          >
            Clear filters
          </Button>
        </div>
      )}
      {picking && (
        <Dialog title="Required ingredient" close={() => setPicker(false)}>
          <SearchList
            active
            choose={(id, item) => {
              cache.setQueryData([user.id, "items/" + id], { item })
              apply([...new Set([...ids, String(id)])])
              setPicker(false)
            }}
          />
        </Dialog>
      )}
    </div>
  )
}

export function ingredients(params: URLSearchParams) {
  return [
    ...new Set((params.get("item_ids") ?? "").split(",").filter((i) => /^[1-9]\d{0,17}$/.test(i))),
  ].slice(0, 50)
}
export function recipeQuery(params: URLSearchParams) {
  const query = limits(params).clean ?? new URLSearchParams()
  const category = categoryFrom(params, recipeCategories)
  if (category) query.set("category", category)
  const ids = ingredients(params)
  if (ids.length) query.set("item_ids", ids.join(","))
  const term = params.get("search")?.trim()
  if (term) query.set("search", term)
  return query
}
