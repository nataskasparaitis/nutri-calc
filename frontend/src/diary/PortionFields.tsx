import { useRef } from "react"
import { positive } from "../foods/food"
import { Field } from "../ui/controls"
import { meals, mealName } from "./model"
import { defaultAmount, portionShares, type Draft } from "./portion"
import { ServingCount } from "./ServingCount"
export function PortionFields({
  draft,
  update,
  serving,
  servingGrams,
  pack,
  batchWeight,
  children,
}: {
  draft: Draft
  update: (value: Draft) => void
  serving?: string
  servingGrams?: number | null
  pack?: number | null
  batchWeight?: number
  children?: import("react").ReactNode
}) {
  const lastGrams = useRef(draft.quantity)
  const weight = batchWeight ?? pack
  const kind = batchWeight ? "batch" : "pack"
  const shares = weight && draft.unit !== "servings" ? portionShares(weight, kind) : []
  const amount = positive(draft.quantity)
  const selected =
    draft.quarters ??
    (kind === "pack" && amount !== 100
      ? shares.find((share) => share.quantity === amount)?.quarters
      : undefined)
  const unit = draft.unit === "millilitres" ? "ml" : "g"
  return (
    <>
      <div className="pair">
        <Field
          label="Date"
          type="date"
          min="1000-01-01"
          max="9999-12-31"
          required
          value={draft.date}
          onChange={(e) => update({ ...draft, date: e.target.value })}
        />
        <div className="field">
          <label htmlFor="meal">Meal</label>
          <select
            id="meal"
            value={draft.meal}
            onChange={(e) => update({ ...draft, meal: e.target.value })}
          >
            {[null, ...meals].map((meal) => (
              <option key={meal ?? ""} value={meal ?? ""}>
                {mealName(meal)}
              </option>
            ))}
          </select>
        </div>
      </div>
      <div className={shares.length && !serving ? "pair pack-amount" : "pair"}>
        {serving && (
          <div className="field">
            <label htmlFor="unit">Measure</label>
            <select
              id="unit"
              value={draft.unit}
              onChange={(e) => {
                const grams = e.target.value === "grams"
                if (!grams) lastGrams.current = draft.quantity
                update({
                  ...draft,
                  unit: grams ? "grams" : "servings",
                  quantity: grams ? lastGrams.current : "1",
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
            value={draft.quantity}
            change={(quantity) => update({ ...draft, quantity })}
          />
        ) : (
          <Field
            label={
              draft.unit === "millilitres"
                ? "Volume (ml)"
                : batchWeight
                  ? "Portion (g)"
                  : "Weight (g)"
            }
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
      {children}
    </>
  )
}
