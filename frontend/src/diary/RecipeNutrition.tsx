import { LabelValues } from "../foods/Preview"
import { keys, missing, type Nutrition } from "./model"
import type { BatchAmounts, RecipeBatch } from "./recipePortion"

export function RecipeNutrition({
  values,
  batch,
  amounts,
}: {
  values: Nutrition
  batch: RecipeBatch
  amounts?: BatchAmounts
}) {
  const known = keys.some((key) => values[key] != null)
  return (
    <>
      {missing(values) && (
        <details className="nutrition-gaps">
          <summary>{known ? "Some nutrients are unknown" : "Nutrition is unknown"}</summary>
          <p>You can still log this portion. These ingredients have missing label values.</p>
          <ul>
            {batch.ingredients.map((line) => {
              const grams = amounts?.ingredient_grams[line.item_id] ?? line.grams
              const gaps = missing(line.per_100g)
              return grams > 0 && gaps ? (
                <li key={line.item_id}>
                  {line.name} · {gaps}
                </li>
              ) : null
            })}
          </ul>
        </details>
      )}
      {known && <LabelValues values={values} />}
    </>
  )
}
