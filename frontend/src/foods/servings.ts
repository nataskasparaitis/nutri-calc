export type ServingSize = { name: string; grams: number }

export type ServingSource = {
  serving_name?: string
  serving_grams?: number
  serving_sizes?: ServingSize[]
}

export function servingSizes(food?: ServingSource | null): ServingSize[] {
  if (food?.serving_sizes?.length) return food.serving_sizes
  if (!food?.serving_name || !food.serving_grams) return []
  return [{ name: food.serving_name, grams: food.serving_grams }]
}

export function servingWeight(food?: ServingSource | null, name?: string) {
  return name ? servingSizes(food).find((s) => s.name === name)?.grams : food?.serving_grams
}
