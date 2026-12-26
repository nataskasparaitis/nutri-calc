import { useRef } from "react"
import { positive } from "../foods/food"
import { Field } from "../ui/controls"
import { meals, mealName } from "./model"
import { packShares, type Draft } from "./portion"
export function PortionFields({
  draft,
  update,
  serving,
  pack,
  children,
}: {
  draft: Draft
  update: (value: Draft) => void
  serving?: string
  pack?: number | null
  children?: import("react").ReactNode
}) {
  const lastGrams = useRef(draft.quantity)
  const shares = pack && draft.unit !== "servings" ? packShares(pack) : []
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
      {children}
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
        <Field
          label={
            draft.unit === "millilitres"
              ? "Volume (ml)"
              : draft.unit === "grams"
                ? children
                  ? "Portion weight (g)"
                  : "Weight (g)"
                : "Number of servings"
          }
          inputMode="decimal"
          required
          value={draft.quantity}
          onChange={(e) => update({ ...draft, quantity: e.target.value })}
        />
        {shares.length > 0 && (
          <div className="field pack-shares" role="group" aria-label="Share of pack">
            <span>
              Pack · {pack} {unit}
            </span>
            <div>
              {shares.map(({ name, label, quantity }) => (
                <button
                  key={name}
                  type="button"
                  aria-label={name + ", " + quantity + " " + unit}
                  aria-pressed={positive(draft.quantity) === quantity}
                  onClick={() => update({ ...draft, quantity: String(quantity) })}
                >
                  {label}
                </button>
              ))}
            </div>
          </div>
        )}
      </div>
    </>
  )
}
