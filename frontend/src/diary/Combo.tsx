import { Plus, X } from "lucide-react"
import { labelValues, positive, type Food } from "../foods/food"
import { Button, Field } from "../ui/controls"
import { keys, type Nutrition } from "./model"

export type Part = { id: number; amount: string; weighed?: boolean }
export const emptyPart: Part = { id: 0, amount: "" }

export function combination(choices: Food[], rows: Part[], portions: number) {
  const values: Nutrition = { calories: 0, protein: 0, carbohydrate: 0, fat: 0, salt: 0 }
  const components = []
  for (const { id, amount, weighed } of rows) {
    const food = choices.find((f) => f.id === id)
    const n = positive(amount)
    if (!food || !n) return null
    const grams = food.menu_basis === "grams" || weighed
    const basis = weighed ? food.package_weight_grams : grams ? 100 : 1
    if (!basis) return null
    components.push({ item_id: id, [grams ? "grams" : "portions"]: n })
    const label = labelValues(food)
    for (const k of keys) {
      const current = values[k],
        value = label[k]
      values[k] =
        current == null || value == null
          ? null
          : current + Math.round(value * 100) * Math.round(n * 100) * (100 / basis)
    }
  }
  for (const k of keys) {
    const value = values[k]
    if (value != null) values[k] = Math.round((value * Math.round(portions * 100)) / 1000000) / 100
  }
  return { values, components }
}

export function Combo({
  choices,
  assortment,
  rows,
  change,
}: {
  choices: Food[]
  assortment?: boolean
  rows: Part[]
  change: (rows: Part[]) => void
}) {
  if (!choices.length) return <p>No labelled components are available for this meal.</p>
  return (
    <div className="stack">
      <strong>{assortment ? "What did you eat from the box?" : "What was in one meal?"}</strong>
      {rows.map((row, i) => {
        const update = (next: Part) => change(rows.map((p, j) => (i === j ? next : p)))
        const selected = choices.find((f) => f.id === row.id)
        const weight =
          assortment && selected?.menu_basis !== "grams" && selected?.package_weight_grams
        return (
          <div className={weight ? "combo-part with-measure" : "combo-part"} key={i}>
            <label>
              Item {i + 1}
              <select
                value={row.id}
                onChange={(event) => {
                  const id = Number(event.target.value)
                  update({
                    id,
                    amount: choices.find((f) => f.id === id)?.menu_basis === "grams" ? "" : "1",
                  })
                }}
              >
                <option value="0">Choose an item</option>
                {choices
                  .filter((f) => f.id === row.id || !rows.some((r) => r.id === f.id))
                  .map((f) => (
                    <option key={f.id} value={f.id}>
                      {f.name.replace(/^.*? · /, "")}
                    </option>
                  ))}
              </select>
            </label>
            {!!weight && (
              <label>
                Measure
                <select
                  value={row.weighed ? "grams" : "portions"}
                  onChange={(e) => {
                    const weighed = e.target.value === "grams"
                    update({ ...row, weighed, amount: weighed ? "" : "1" })
                  }}
                >
                  <option value="portions">Portion ({weight} g)</option>
                  <option value="grams">Grams</option>
                </select>
              </label>
            )}
            {selected && (
              <Field
                label={weight ? "Amount" : selected.menu_basis === "grams" ? "Grams" : "Portions"}
                inputMode="decimal"
                value={row.amount}
                onChange={(e) => update({ ...row, amount: e.target.value })}
              />
            )}
            {rows.length > 1 && (
              <Button
                className="soft"
                aria-label={"Remove item " + (i + 1)}
                icon={X}
                onClick={() => change(rows.filter((_, j) => i !== j))}
              />
            )}
          </div>
        )
      })}
      {rows.length < Math.min(16, choices.length) && (
        <Button
          className="soft"
          icon={Plus}
          disabled={rows.some((r) => !r.id)}
          onClick={() => change([...rows, emptyPart])}
        >
          Add another item
        </Button>
      )}
    </div>
  )
}
