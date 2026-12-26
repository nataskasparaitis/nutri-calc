import { Field } from "../ui/controls"
import { meals, mealName } from "./model"
import type { Draft } from "./portion"
export function PortionFields({
  draft,
  update,
  serving,
  children,
}: {
  draft: Draft
  update: (value: Draft) => void
  serving?: string
  children?: import("react").ReactNode
}) {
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
      <div className="pair">
        {serving && (
          <div className="field">
            <label htmlFor="unit">Measure</label>
            <select
              id="unit"
              value={draft.unit}
              onChange={(e) => {
                const grams = e.target.value === "grams"
                update({
                  ...draft,
                  unit: grams ? "grams" : "servings",
                  quantity: grams ? "100" : "1",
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
      </div>
    </>
  )
}
