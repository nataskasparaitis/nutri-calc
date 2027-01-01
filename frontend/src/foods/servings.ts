export type ServingSize = { name: string } & (
  { grams: number; millilitres?: never } | { millilitres: number; grams?: never }
)

export type ServingSource = {
  serving_name?: string
  serving_grams?: number
  serving_millilitres?: number
  serving_sizes?: ServingSize[]
}

export type ServingMeasure = { serving_name: string; servings: number } & (
  | { serving_grams: number; serving_millilitres?: never }
  | { serving_millilitres: number; serving_grams?: never }
)

export function servingSizes(food?: ServingSource | null): ServingSize[] {
  if (food?.serving_sizes?.length) return food.serving_sizes
  if (!food?.serving_name) return []
  if (food.serving_millilitres)
    return [{ name: food.serving_name, millilitres: food.serving_millilitres }]
  return food.serving_grams ? [{ name: food.serving_name, grams: food.serving_grams }] : []
}

export function sizeAmount(size: ServingSize) {
  return size.millilitres ?? size.grams
}

export function sizeLabel(size: ServingSize) {
  return sizeAmount(size) + (size.millilitres != null ? " ml" : " g")
}

export function servingQuantity(food?: ServingSource | null, name?: string) {
  if (!name) return food?.serving_millilitres ?? food?.serving_grams
  const size = servingSizes(food).find((s) => s.name === name)
  return size && sizeAmount(size)
}

export function servingMeasure(size: ServingSize, servings: number): ServingMeasure {
  const common = { serving_name: size.name, servings }
  return size.millilitres != null
    ? { ...common, serving_millilitres: size.millilitres }
    : { ...common, serving_grams: size.grams }
}
