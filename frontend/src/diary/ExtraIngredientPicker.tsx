import { ArrowLeft, Plus } from "lucide-react"
import { useState } from "react"
import { createPortal } from "react-dom"
import { SearchList } from "../foods/SearchList"
import { FoodPhoto } from "../foods/FoodPhoto"
import { perHundred, positive, type Food } from "../foods/food"
import { servingSizes } from "../foods/servings"
import { Button, Dialog } from "../ui/controls"
import { AmountFields } from "./AmountFields"
import { foodAmount, portionQuantity, type AmountDraft } from "./portion"
import type { BatchIngredient } from "./recipePortion"

type Props = {
  included: ReadonlySet<number>
  add: (line: BatchIngredient) => void
  close: () => void
}

export default function ExtraIngredientPicker({ included, add, close }: Props) {
  const [food, choose] = useState<Food>()
  // Keep the search and amount controls outside the diary form.
  return createPortal(
    <Dialog title="Add ingredient to this log" close={close}>
      <SearchList active={!food} included={included} choose={(_, item) => choose(item)} />
      {food && <ExtraAmount food={food} add={add} back={() => choose(undefined)} />}
    </Dialog>,
    document.body,
  )
}

function ExtraAmount({ food, add, back }: Pick<Props, "add"> & { food: Food; back: () => void }) {
  const initial = foodAmount(food)
  const [draft, update] = useState<AmountDraft>(initial)
  const amount = portionQuantity(draft, food)
  const volume = initial.unit === "millilitres"
  const name = draft.servingName ?? food.serving_name
  const size = servingSizes(food).find((s) => s.name === name)
  function submit() {
    if (!amount || !food.ingredient_version) return
    const common = {
      item_id: food.id,
      name: food.name,
      estimate: food.nutrition_estimate,
      extra: true,
      pendingVersion: food.ingredient_version,
    }
    if (volume) {
      const ratio =
        food.package_weight_grams && food.package_volume_ml
          ? food.package_weight_grams / food.package_volume_ml
          : null
      add({ ...common, millilitres: amount, per_100ml: perHundred(food), grams_per_ml: ratio })
    } else {
      const count = draft.unit === "servings" && positive(draft.quantity)
      const measure =
        count && size
          ? {
              serving_name: size.name,
              serving_grams: size.grams,
              servings: count,
            }
          : undefined
      add({
        ...common,
        grams: amount,
        per_100g: perHundred(food),
        serving_sizes: servingSizes(food),
        measure,
      })
    }
  }
  return (
    <form
      className="stack portion-form ingredient-form"
      onSubmit={(event) => {
        event.preventDefault()
        event.stopPropagation()
        submit()
      }}
    >
      <Button className="plain" icon={ArrowLeft} onClick={back}>
        Choose another food
      </Button>
      <div className="row ingredient-summary">
        <FoodPhoto size="picker" source={food.image_url} />
        <strong>{food.name}</strong>
      </div>
      <p className="small">
        Enter the amount for the whole batch. Your saved recipe stays the same.
      </p>
      <AmountFields
        inlineMeasures
        draft={draft}
        update={update}
        serving={volume ? undefined : food}
        pack={initial.pack}
        weightLabel="Ingredient weight (g)"
      />
      {draft.unit === "servings" && size && amount && (
        <small>
          {draft.quantity} × {size.grams} g = {amount} g
        </small>
      )}
      {!amount && <small role="alert">Enter a positive amount with up to two decimals.</small>}
      {!food.ingredient_version && (
        <small role="alert">Reload the page to get the latest food details.</small>
      )}
      <Button type="submit" icon={Plus} disabled={!amount || !food.ingredient_version}>
        Add to this log
      </Button>
    </form>
  )
}
