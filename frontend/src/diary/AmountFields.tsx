import "../foods/foods.css"
import { useId, useRef } from "react"
import {
  servingSizes,
  servingWeight,
  type ServingSource,
  type ServingSize,
} from "../foods/servings"
import { positive } from "../foods/food"
import { Field } from "../ui/controls"
import {
  defaultAmount,
  portionShares,
  servingCount,
  portionQuantity,
  type AmountDraft,
} from "./portion"
import { ServingCount } from "./ServingCount"
import { IngredientMeasure } from "./IngredientMeasure"

export type AmountOptions = {
  serving?: ServingSource | null
  editing?: boolean
  pack?: number | null
  batchWeight?: number
}

export function AmountFields({
  draft,
  update,
  serving,
  editing = false,
  pack,
  batchWeight,
  weightLabel = "Weight (g)",
  inlineMeasures = false,
  error,
}: AmountOptions & {
  draft: AmountDraft
  update: (value: AmountDraft) => void
  weightLabel?: string
  inlineMeasures?: boolean
  error?: string
}) {
  const measureId = useId()
  const sizes = servingSizes(serving)
  const servingGrams = servingWeight(serving, draft.servingName)
  const lastGrams = useRef(String(portionQuantity(draft, serving) ?? ""))
  const weight = batchWeight ?? pack
  const kind = batchWeight ? "batch" : "pack"
  const shares = weight && draft.unit !== "servings" ? portionShares(weight, kind) : []
  const amount = positive(draft.quantity)
  const selected =
    draft.quarters ??
    (editing || (kind === "pack" && amount !== 100)
      ? shares.find((share) => share.quantity === amount)?.quarters
      : undefined)
  const unit = draft.unit === "millilitres" ? "ml" : "g"

  function measureValue(name?: string) {
    return sizes.length > 1 ? "servings:" + name : "servings"
  }

  function chooseMeasure(size?: ServingSize) {
    if (!size) {
      const converted = editing ? portionQuantity(draft, serving) : null
      update({
        ...draft,
        unit: "grams",
        servingName: undefined,
        quantity: String(converted ?? lastGrams.current),
      })
      return
    }
    const switching = draft.unit === "servings"
    if (!switching) lastGrams.current = draft.quantity
    const converted = amount && servingCount(amount, size.grams)
    update({
      ...draft,
      unit: "servings",
      servingName: sizes.length > 1 ? size.name : undefined,
      quarters: editing ? undefined : draft.quarters,
      quantity: switching ? draft.quantity : editing ? String(converted ?? "") : "1",
    })
  }
  if (draft.unit === "batch_fraction")
    return (
      <div className="field pack-shares" role="group" aria-label="Share of batch">
        <span>How much of the batch did you eat?</span>
        <div>
          {portionShares(1, "batch").map(({ name, label, quantity }) => (
            <button
              type="button"
              key={name}
              aria-label={name}
              aria-pressed={amount === quantity}
              onClick={() =>
                update({ ...draft, quantity: amount === quantity ? "" : String(quantity) })
              }
            >
              {label}
            </button>
          ))}
        </div>
        <small>To log grams, add the cooked weight under Batch and serving.</small>
      </div>
    )
  return (
    <div className={shares.length && !sizes.length ? "pair pack-amount" : "pair"}>
      {sizes.length > 0 &&
        (inlineMeasures ? (
          <div className="field ingredient-unit-field">
            <span>Measure</span>
            <IngredientMeasure
              label="Measure"
              sizes={sizes}
              selected={
                draft.unit === "servings"
                  ? sizes.find((size) => size.name === (draft.servingName ?? serving?.serving_name))
                  : undefined
              }
              choose={chooseMeasure}
            />
          </div>
        ) : (
          <div className="field">
            <label htmlFor={measureId}>Measure</label>
            <select
              id={measureId}
              value={draft.unit === "servings" ? measureValue(draft.servingName) : "grams"}
              onChange={(e) =>
                chooseMeasure(sizes.find((size) => measureValue(size.name) === e.target.value))
              }
            >
              <option value="grams">Grams</option>
              {sizes.map((size) => (
                <option key={size.name} value={measureValue(size.name)}>
                  {batchWeight && !editing ? size.name + " · " + size.grams + " g" : size.name}
                </option>
              ))}
            </select>
          </div>
        ))}
      {draft.unit === "servings" && servingGrams ? (
        <ServingCount
          grams={servingGrams}
          error={error}
          value={draft.quantity}
          change={(quantity) => update({ ...draft, quantity })}
        />
      ) : (
        <Field
          label={
            draft.unit === "millilitres" ? "Volume (ml)" : batchWeight ? "Portion (g)" : weightLabel
          }
          error={error}
          inputMode="decimal"
          required
          value={draft.quantity}
          onChange={(e) =>
            update({
              ...draft,
              quantity: e.target.value,
              quarters: undefined,
            })
          }
        />
      )}
      {shares.length > 0 && (
        <div className="field pack-shares" role="group" aria-label={"Share of " + kind}>
          <span>
            {batchWeight ? "Batch" : "Pack"} · {weight} {unit}
          </span>
          <div>
            {shares.map(({ name, label, quantity, quarters }) => (
              <button
                key={name}
                type="button"
                aria-label={name + ", " + quantity + " " + unit}
                disabled={quantity > 99999.99}
                aria-pressed={selected === quarters}
                onClick={() =>
                  update({
                    ...draft,
                    quantity: selected === quarters ? defaultAmount : String(quantity),
                    quarters: selected === quarters ? undefined : quarters,
                  })
                }
              >
                {label}
              </button>
            ))}
          </div>
        </div>
      )}
    </div>
  )
}
