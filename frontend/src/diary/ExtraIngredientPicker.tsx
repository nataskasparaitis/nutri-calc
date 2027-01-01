import { ArrowLeft, Plus } from "lucide-react"
import { useState } from "react"
import { createPortal } from "react-dom"
import { SearchList } from "../foods/SearchList"
import { FoodPhoto } from "../foods/FoodPhoto"
import { perHundred, positive, type Food } from "../foods/food"
import { servingMeasure, servingSizes, sizeLabel } from "../foods/servings"
import { Button, Dialog } from "../ui/controls"
import { AmountFields } from "./AmountFields"
import { foodAmount, portionQuantity, type AmountDraft } from "./portion"
import type { BatchIngredient } from "./recipePortion"

type Props = {
  requireCalories?: boolean
  included: ReadonlySet<number>
  add: (line: BatchIngredient) => void
  close: () => void
}

export default function ExtraIngredientPicker({ included, add, close, requireCalories }: Props) {
  const [food, choose] = useState<Food>()
  // Keep the search and amount controls outside the diary form.
  return createPortal(
    <Dialog title="Add ingredient to this log" close={close}>
      <SearchList active={!food} included={included} choose={(_, item) => choose(item)} />
      {food && (
        <ExtraAmount
          requireCalories={requireCalories}
          food={food}
          add={add}
          back={() => choose(undefined)}
        />
      )}
    </Dialog>,
    document.body,
  )
}

function ExtraAmount({
  food,
  add,
  back,
  requireCalories,
}: Pick<Props, "add" | "requireCalories"> & { food: Food; back: () => void }) {
  const initial = foodAmount(food)
  const [draft, update] = useState<AmountDraft>(initial)
  const amount = portionQuantity(draft, food)
  const volume = initial.unit === "millilitres"
  const name = draft.servingName ?? food.serving_name
  const size = servingSizes(food).find((s) => s.name === name)
  const unlabelled = requireCalories && perHundred(food).calories == null
  function submit() {
    if (unlabelled || !amount || !food.ingredient_version) return
    const count = draft.unit === "servings" && positive(draft.quantity)
    const common = {
      serving_sizes: servingSizes(food).filter((s) => (s.millilitres != null) === volume),
      measure: count && size ? servingMeasure(size, count) : undefined,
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
      add({
        ...common,
        grams: amount,
        per_100g: perHundred(food),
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
        Enter the amount for the whole batch.{" "}
        {!requireCalories && "Your saved recipe stays the same."}
      </p>
      <AmountFields
        inlineMeasures
        draft={draft}
        update={update}
        serving={food}
        pack={initial.pack}
        weightLabel="Ingredient weight (g)"
      />
      {draft.unit === "servings" && size && amount && (
        <small>
          {draft.quantity} × {sizeLabel(size)} = {amount} {volume ? "ml" : "g"}
        </small>
      )}
      {!amount && <small role="alert">Enter a positive amount with up to two decimals.</small>}
      {!food.ingredient_version && (
        <small role="alert">Reload the page to get the latest food details.</small>
      )}
      {unlabelled && (
        <small role="alert">Choose a food with a calorie label to estimate this dish.</small>
      )}
      <Button
        type="submit"
        icon={Plus}
        disabled={unlabelled || !amount || !food.ingredient_version}
      >
        Add to this log
      </Button>
    </form>
  )
}
