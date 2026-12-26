import { useEffect, useState } from "react"
import { keys, names, amount, type Nutrition } from "../diary/model"
import { foodNutrition, labelUnit, perHundred, type Food } from "./food"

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

export function NutritionLabel({ food }: { food: Food }) {
  const values = perHundred(food)
  if (keys.every((key) => values[key] == null)) return null
  return (
    <details className="nutrition-label">
      <summary>Nutrition per 100 {labelUnit(food)}</summary>
      <LabelValues values={values} />
    </details>
  )
}
