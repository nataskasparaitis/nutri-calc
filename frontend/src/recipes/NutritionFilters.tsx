import { useState } from "react"
import { X, SlidersHorizontal } from "lucide-react"
import { keys, names, type Nutrient } from "../diary/model"
import { Button, Field, Dialog } from "../ui/controls"

const fields = ["min", "max"] as const
const unit = (key: Nutrient) => (key === "calories" ? "kcal" : "g")

export function limits(input: URLSearchParams) {
  const clean = new URLSearchParams()
  for (const key of keys) {
    for (const field of fields) {
      const name = field + "_" + key
      const raw = input.get(name)?.trim()
      if (!raw) continue
      if (!/^\d{1,9}([,.]\d{1,2})?$/.test(raw))
        return { error: names[key] + " needs a nonnegative amount with up to two decimals." }
      clean.set(name, raw.replace(",", "."))
    }
    if (
      clean.has("min_" + key) &&
      clean.has("max_" + key) &&
      Number(clean.get("min_" + key)) > Number(clean.get("max_" + key))
    )
      return { error: names[key] + " minimum must not exceed the maximum." }
  }
  return { clean }
}

type Props = { params: URLSearchParams; apply: (next: URLSearchParams) => void }
export function NutritionFilters({ params, apply }: Props) {
  const [draft, set] = useState<URLSearchParams>()
  const current = limits(params).clean ?? new URLSearchParams()
  const result = limits(draft ?? current)
  return (
    <>
      <Button icon={SlidersHorizontal} className="soft" onClick={() => set(current)}>
        Nutrients
      </Button>
      {keys.map((k) =>
        fields.map((field) => {
          const name = field + "_" + k
          const value = current.get(name)
          const label = names[k] + (field === "min" ? " ≥ " : " ≤ ") + value + " " + unit(k)
          return (
            value && (
              <Button
                className="soft"
                key={name}
                aria-label={"Remove " + label}
                onClick={() => {
                  const next = new URLSearchParams(current)
                  next.delete(name)
                  apply(next)
                }}
              >
                {label}
                <X size={16} />
              </Button>
            )
          )
        }),
      )}
      {draft && (
        <Dialog title="Nutrients per whole recipe" close={() => set(undefined)}>
          <form
            className="stack"
            onSubmit={(e) => {
              e.preventDefault()
              if (result.clean) {
                apply(result.clean)
                set(undefined)
              }
            }}
          >
            <small>
              Leave either limit blank for no restriction. Recipes missing a selected nutrient are
              excluded.
            </small>
            {keys.map((k) => (
              <div key={k} className="pair">
                {fields.map((field) => {
                  const name = field + "_" + k
                  return (
                    <Field
                      key={name}
                      inputMode="decimal"
                      label={names[k] + " " + field + " (" + unit(k) + ")"}
                      value={draft.get(name) ?? ""}
                      onChange={(e) => {
                        const next = new URLSearchParams(draft)
                        next.set(name, e.target.value)
                        set(next)
                      }}
                    />
                  )
                })}
              </div>
            ))}
            {result.error && <p role="alert">{result.error}</p>}
            <Button type="submit" disabled={!result.clean}>
              Apply limits
            </Button>
          </form>
        </Dialog>
      )}
    </>
  )
}
