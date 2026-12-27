import "../foods/foods.css"
import { CalendarDays } from "lucide-react"
import { useRef, useState } from "react"
import { positive } from "../foods/food"
import { Button, Field } from "../ui/controls"
import { meals, mealName } from "./model"
import { defaultAmount, portionShares, servingCount, portionQuantity, type Draft } from "./portion"
import { ServingCount } from "./ServingCount"
export function PortionFields({
  draft,
  update,
  serving,
  servingGrams,
  editing = false,
  pack,
  batchWeight,
  children,
}: {
  draft: Draft
  update: (value: Draft) => void
  serving?: string
  editing?: boolean
  servingGrams?: number | null
  pack?: number | null
  batchWeight?: number
  children?: import("react").ReactNode
}) {
  const [showDate, setShowDate] = useState(false)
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
  const dateField = (
    <Field
      label="Date"
      type="date"
      min="1000-01-01"
      max="9999-12-31"
      required
      value={draft.date}
      onChange={(e) => update({ ...draft, date: e.target.value })}
    />
  )
  const unit = draft.unit === "millilitres" ? "ml" : "g"
  return (
    <>
      <div className="pair">
        {!editing && dateField}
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
        {editing &&
          (showDate ? (
            dateField
          ) : (
            <Button
              className="plain change-day"
              icon={CalendarDays}
              onClick={() => setShowDate(true)}
            >
              Change day
            </Button>
          ))}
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
