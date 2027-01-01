import { Calculator, Plus, Trash2, X } from "lucide-react"
import { lazy, Suspense, useState } from "react"
import { positive } from "../foods/food"
import { ServingCount } from "./ServingCount"
import { Button, Loading } from "../ui/controls"
import { IngredientField } from "./IngredientFields"
import {
  ingredientInput,
  recalculate,
  portionNutrition,
  type IngredientInput,
  type BatchIngredient,
} from "./recipePortion"

const ExtraIngredientPicker = lazy(() => import("./ExtraIngredientPicker"))

export type MeasuredBatch = {
  lines: BatchIngredient[]
  amounts: Record<number, IngredientInput>
  portions: string
}

export function estimate(batch: MeasuredBatch, eaten: number) {
  const portions = positive(batch.portions)
  if (!portions) return null
  const result = recalculate(
    { version: "", cooked_weight_grams: null, ingredients: batch.lines },
    { amounts: batch.amounts },
  )
  if (!result || result.total.calories == null) return null
  const components = []
  for (const line of batch.lines) {
    const amount = result.quantities[line.item_id]
    if (!amount || !line.pendingVersion) return null
    components.push({
      item_id: line.item_id,
      ingredient_version: line.pendingVersion,
      [line.millilitres != null ? "millilitres" : "grams"]: amount,
    })
  }
  return {
    values: portionNutrition({ total: result.total, weight_grams: portions }, eaten),
    components,
    portions,
  }
}

export function MenuEstimate({
  batch,
  change,
}: {
  batch: MeasuredBatch | null
  change: (next: MeasuredBatch | null) => void
}) {
  const [picking, setPicking] = useState(false)
  if (!batch)
    return (
      <Button
        className="soft"
        icon={Calculator}
        onClick={() => change({ lines: [], amounts: {}, portions: "1" })}
      >
        Estimate from ingredients
      </Button>
    )
  const { lines, amounts } = batch
  return (
    <div className="ingredient-adjust">
      <div className="ingredient-body">
        <p className="small">
          Enter portions eaten above and ingredients for the full batch below. Only your diary will
          use this estimate.
        </p>
        <ServingCount
          portionLabel="Portions made"
          size={1}
          unit="portions"
          value={batch.portions}
          change={(portions) => change({ ...batch, portions })}
        />
        {lines.map((line) => (
          <div className="ingredient-line" key={line.item_id}>
            <div className="row spread ingredient-extra">
              <small>Ingredient</small>
              <Button
                className="plain"
                icon={Trash2}
                aria-label={"Remove " + line.name}
                onClick={() => {
                  const next = { ...amounts }
                  delete next[line.item_id]
                  change({ ...batch, lines: lines.filter((item) => item !== line), amounts: next })
                }}
              >
                Remove
              </Button>
            </div>
            <IngredientField
              line={line}
              disabled={false}
              input={amounts[line.item_id] ?? ingredientInput(line)}
              change={(input) =>
                change({ ...batch, amounts: { ...amounts, [line.item_id]: input } })
              }
            />
          </div>
        ))}
        <div className="row spread wrap ingredient-actions">
          <Button
            className="plain"
            icon={Plus}
            disabled={lines.length >= 16}
            onClick={() => setPicking(true)}
          >
            Add ingredient
          </Button>
          <Button className="plain" icon={X} onClick={() => change(null)}>
            Discard estimate
          </Button>
        </div>
        {picking && (
          <Suspense fallback={<Loading />}>
            <ExtraIngredientPicker
              requireCalories
              included={new Set(lines.map((line) => line.item_id))}
              close={() => setPicking(false)}
              add={(line) => {
                change({ ...batch, lines: [...lines, line] })
                setPicking(false)
              }}
            />
          </Suspense>
        )}
      </div>
    </div>
  )
}
