import { useEffect, useState } from "react"
import { keys, names, amount, type Nutrition } from "../diary/model"
import { foodNutrition, portionMenu, labelUnit, labelValues, type Food } from "./food"

export function useDebounce<T>(input: T) {
  const [settled, set] = useState(input)
  useEffect(() => {
    const timer = window.setTimeout(() => set(input), 250)
    return () => clearTimeout(timer)
  }, [input])
  return settled
}
export function LabelValues({ values }: { values: Nutrition | null }) {
  return (
    <dl className="values">
      {keys.map((k) => (
        <div key={k} className={k}>
          <dt>{names[k]}</dt>
          <dd className={values?.[k] == null ? "muted" : undefined}>
            {amount(values?.[k], k === "calories" ? "kcal" : "g")}
          </dd>
        </div>
      ))}
    </dl>
  )
}
export function Preview({ food, quantity }: { food: Food; quantity: number | null }) {
  if (!quantity)
    return <p className="muted">Enter a positive amount with up to two decimal places.</p>
  return <LabelValues values={foodNutrition(food, quantity)} />
}

export function NutritionLabel({
  food,
  collapsible = false,
}: {
  food: Food
  collapsible?: boolean
}) {
  const values = labelValues(food)
  if (keys.every((key) => values[key] == null)) {
    return collapsible ? null : <p>No nutrition label available.</p>
  }
  const heading = portionMenu(food)
    ? "Nutrition per portion"
    : "Nutrition per 100 " + labelUnit(food)
  if (!collapsible)
    return (
      <>
        <h2 aria-live="polite">{heading}</h2>
        <LabelValues values={values} />
      </>
    )
  return (
    <details className="nutrition-label">
      <summary>{heading}</summary>
      <LabelValues values={values} />
    </details>
  )
}
