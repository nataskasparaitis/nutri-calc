import type { SavedPortion } from "./model"
import { portionShares } from "./portion"

function portionDescription(entry: SavedPortion) {
  const { measure, batch_weight_grams: batch } = entry
  // Serving names are free text in any language. Preserve the user's spelling.
  if (measure?.servings && measure.serving_name)
    return measure.servings + " × " + measure.serving_name
  if (!batch) return
  const share = portionShares(batch, "batch").find((option) => option.quantity === entry.grams)
  if (share) return share.label + " batch"
}

export function menuQuantity(n: number) {
  return n + (n === 1 ? " portion" : " portions")
}

export function portionLabel(entry: SavedPortion) {
  if (entry.portions != null) return menuQuantity(entry.portions)
  const amount =
    entry.batch_fraction != null
      ? fractionLabel(entry.batch_fraction)
      : entry.millilitres != null
        ? entry.millilitres + " ml"
        : entry.grams + " g"
  return [portionDescription(entry), amount, entry.estimated && "Estimated nutrition"]
    .filter(Boolean)
    .join(" · ")
}

export function fractionLabel(fraction: number) {
  const part = portionShares(1, "batch").find((share) => share.quantity === fraction)
  return (part?.label ?? Math.round(100 * fraction) + "%") + " batch"
}
