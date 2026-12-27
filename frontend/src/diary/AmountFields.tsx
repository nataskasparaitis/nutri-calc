import "../foods/foods.css"
import { useId, useRef } from "react"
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

export type AmountOptions = {
  serving?: string
  editing?: boolean
  servingGrams?: number | null
  pack?: number | null
  batchWeight?: number
}

export function AmountFields({
  draft,
  update,
  serving,
  servingGrams,
  editing = false,
  pack,
  batchWeight,
  weightLabel = "Weight (g)",
  error,
}: AmountOptions & {
  draft: AmountDraft
  update: (value: AmountDraft) => void
  weightLabel?: string
  error?: string
}) {
  const measureId = useId()
  const lastGrams = useRef(String(portionQuantity(draft, servingGrams) ?? ""))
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
  return (
    <div className={shares.length && !serving ? "pair pack-amount" : "pair"}>
      {serving && (
        <div className="field">
          <label htmlFor={measureId}>Measure</label>
          <select
            id={measureId}
            value={draft.unit}
            onChange={(e) => {
              const grams = e.target.value === "grams"
              if (!grams) lastGrams.current = draft.quantity
              const converted = grams
                ? portionQuantity(draft, servingGrams)
                : amount && servingGrams && servingCount(amount, servingGrams)
              update({
                ...draft,
                quarters: editing ? undefined : draft.quarters,
                unit: grams ? "grams" : "servings",
                quantity: editing
                  ? String(converted ?? (grams ? lastGrams.current : ""))
                  : grams
                    ? lastGrams.current
                    : "1",
              })
            }}
          >
            <option value="grams">Grams</option>
            <option value="servings">{serving}</option>
          </select>
        </div>
      )}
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
