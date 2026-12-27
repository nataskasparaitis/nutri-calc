import { Link } from "react-router-dom"
import { useAccount } from "../auth/session"
import { LabelValues } from "../foods/Preview"
import { keys, missing, type Nutrition } from "./model"
import { ingredientAmount, type BatchAmounts, type RecipeBatch } from "./recipePortion"

type Ingredient = RecipeBatch["ingredients"][number]

function conversionNeeds(label: NonNullable<Ingredient["volume_label"]>) {
  if (label.package_volume_ml)
    return "the net weight of the " + label.package_volume_ml + " ml pack"
  if (label.package_weight_grams)
    return "the volume of the " + label.package_weight_grams + " g pack"
  return "the weight and volume of the same pack"
}

function IngredientGap({
  line,
  grams,
  saved,
}: {
  line: Ingredient
  grams: number
  saved: boolean
}) {
  const { admin } = useAccount()
  const label = line.volume_label
  const gaps = missing(label?.per_100ml ?? line.per_100ml ?? line.per_100g)
  return (
    <li>
      <strong>{line.name}</strong>
      {label && (
        <div>
          Nutrition is saved per 100 ml. To calculate a {grams} g portion, we need{" "}
          {conversionNeeds(label)}.
          {admin && !saved && (
            <div>
              Check the printed label. If it says per 100 g, correct the label basis.{" "}
              <Link to={"/foods/" + line.item_id + "/edit"}>Edit food</Link>
            </div>
          )}
        </div>
      )}
      {gaps && <div>Missing values · {gaps}</div>}
    </li>
  )
}

export function RecipeNutrition({
  values,
  batch,
  amounts,
  saved = false,
}: {
  values: Nutrition
  batch: RecipeBatch
  amounts?: BatchAmounts
  saved?: boolean
}) {
  const known = keys.some((key) => values[key] != null)
  const gaps = batch.ingredients
    .map((line) => ({
      line,
      grams:
        amounts?.ingredient_grams?.[line.item_id] ??
        amounts?.ingredient_millilitres?.[line.item_id] ??
        ingredientAmount(line),
    }))
    .filter(({ line, grams }) => grams > 0 && missing(line.per_100ml ?? line.per_100g))
  const conversion = gaps.some(({ line }) => line.volume_label)
  return (
    <>
      {missing(values) && (
        <details className="nutrition-gaps" open={conversion}>
          <summary>
            {conversion
              ? "Can’t convert millilitres to grams"
              : known
                ? "Some nutrients are unknown"
                : "Nutrition is unknown"}
          </summary>
          <ul>
            {gaps.map(({ line, grams }) => (
              <IngredientGap key={line.item_id} line={line} grams={grams} saved={saved} />
            ))}
          </ul>
          <p>
            {saved
              ? "This entry uses the labels saved when you logged it."
              : "You can still log this portion."}
          </p>
        </details>
      )}
      {known && <LabelValues values={values} />}
    </>
  )
}
