import { ChevronDown } from "lucide-react"
import { useId } from "react"
import { decimal } from "../foods/food"
import { servingAmount } from "./portion"
import "./servingCount.css"

const counts = [0.25, 0.5, 0.75, 1, 1.5, 2, 2.5, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]

export function ServingCount({
  size,
  unit,
  value,
  change,
  error,
  ingredient,
  disabled,
  descriptionId,
  portionLabel,
}: {
  size: number
  unit: "g" | "ml" | "portions"
  value: string
  error?: string
  ingredient?: string
  disabled?: boolean
  descriptionId?: string
  portionLabel?: string
  change: (value: string) => void
}) {
  const id = useId()
  const options = counts.filter((n) => servingAmount(n, size) !== null)
  if (ingredient) options.unshift(0)
  const count = decimal(value)
  return (
    <div className={ingredient ? undefined : "field"}>
      {!ingredient && (
        <label htmlFor={id}>
          {unit === "portions" ? (portionLabel ?? "Number of portions") : "Number of servings"}
        </label>
      )}
      <div className="serving-count">
        <input
          id={id}
          aria-label={ingredient ? "Number of servings for " + ingredient : undefined}
          disabled={disabled}
          inputMode="decimal"
          aria-invalid={!!error}
          aria-describedby={error ? id + "-error" : descriptionId}
          required
          value={value}
          onChange={(e) => change(e.target.value)}
        />
        <div className="serving-picker">
          <ChevronDown size={20} aria-hidden="true" />
          <select
            aria-label={
              unit === "portions"
                ? portionLabel
                  ? "Choose " + portionLabel.toLowerCase()
                  : "Choose portion count"
                : ingredient
                  ? "Choose serving count for " + ingredient
                  : "Choose serving count"
            }
            disabled={disabled}
            aria-describedby={descriptionId}
            value={count !== null && options.includes(count) ? count : ""}
            onChange={(e) => change(e.target.value)}
          >
            <option value="" disabled>
              Custom
            </option>
            {options.map((n) => (
              <option key={n} value={n}>
                {unit === "portions" ? (
                  n
                ) : (
                  <>
                    {n} · {n === 0 ? 0 : servingAmount(n, size)} {unit}
                  </>
                )}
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
