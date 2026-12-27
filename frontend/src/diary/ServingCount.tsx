import { ChevronDown } from "lucide-react"
import { useId } from "react"
import { positive } from "../foods/food"
import { servingAmount } from "./portion"
import "./servingCount.css"

const counts = [0.25, 0.5, 0.75, 1, 1.5, 2, 2.5, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]

export function ServingCount({
  grams,
  value,
  change,
  error,
}: {
  grams: number
  value: string
  error?: string
  change: (value: string) => void
}) {
  const id = useId()
  const options = counts.filter((n) => servingAmount(n, grams) !== null)
  const count = positive(value)
  return (
    <div className="field">
      <label htmlFor={id}>Number of servings</label>
      <div className="serving-count">
        <input
          id={id}
          inputMode="decimal"
          aria-invalid={!!error}
          aria-describedby={error ? id + "-error" : undefined}
          required
          value={value}
          onChange={(e) => change(e.target.value)}
        />
        <div className="serving-picker">
          <ChevronDown size={20} aria-hidden="true" />
          <select
            aria-label="Choose serving count"
            value={count && options.includes(count) ? count : ""}
            onChange={(e) => change(e.target.value)}
          >
            <option value="" disabled>
              Custom
            </option>
            {options.map((n) => (
              <option key={n} value={n}>
                {n} · {servingAmount(n, grams)} g
              </option>
            ))}
          </select>
        </div>
      </div>
      {error && (
        <small className="error" id={id + "-error"}>
          {error}
        </small>
      )}
    </div>
  )
}
