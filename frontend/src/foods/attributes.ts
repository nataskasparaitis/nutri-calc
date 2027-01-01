import type { ServingSize } from "./servings"
import { externalImage } from "../api/external"
import { barcodeError } from "./barcodeCheck"
import { keys } from "../diary/model"
import { positive, decimal } from "./food"
export function attributes(input: FormData) {
  const read = (key: string) => String(input.get(key) ?? "").trim()
  const errors: Record<string, string> = {}
  const fields: Record<string, string | number | null | ServingSize[]> = {
    name: read("name"),
    ...(read("category") && { category: read("category") }),
    barcode: read("barcode") || null,
    image_url: read("image_url") || null,
  }
  if (!fields.name) errors.name = "Enter a name."
  if (fields.image_url && !externalImage(String(fields.image_url)))
    errors.image_url = "Use an HTTPS address without credentials."
  const invalid = fields.barcode && barcodeError(String(fields.barcode))
  if (invalid) errors.barcode = invalid
  for (const key of ["package_weight_grams", "package_volume_ml"]) {
    if (!input.has(key)) continue
    const raw = read(key)
    const weight = Number(raw.replace(",", "."))
    if (raw && (!/^\d{1,7}([.,]\d{1,2})?$/.test(raw) || weight <= 0))
      errors[key] =
        "Enter a positive " +
        (key === "package_volume_ml" ? "volume" : "weight") +
        " with up to two decimals."
    fields[key] = raw ? weight : null
  }
  const menu = read("category") === "restaurants"
  if (menu) {
    fields.restaurant = read("restaurant")
    if (!fields.restaurant) errors.restaurant = "Enter the restaurant name."
  }
  const portion = menu && !input.has("label_unit")
  const volume = read("label_unit") === "ml"
  const sizes = readSizes(input, errors, volume)
  if (input.has("remove_serving") || sizes.length) fields.serving_sizes = sizes
  for (const k of keys) {
    const key = k + (portion ? "_per_portion" : volume ? "_per_100ml" : "_per_100g")
    if (input.has("label_unit")) fields[k + (volume ? "_per_100g" : "_per_100ml")] = null
    const text = read(key)
    const value = decimal(text)
    const max = portion ? 9999.99 : k === "calories" ? 999.99 : 100
    if (text && (value === null || value > max))
      errors[key] = "Enter 0 to " + max + " with up to two decimals."
    fields[key] = value
  }
  return { errors, fields }
}

function readSizes(input: FormData, errors: Record<string, string>, volume: boolean) {
  const names = input.getAll("serving_name").map((value) => String(value).trim())
  const key = volume ? "serving_millilitres" : "serving_grams"
  const amounts = input.getAll(key)
  const seen = new Set<string>()
  const sizes: ServingSize[] = []
  names.forEach((name, index) => {
    const value = String(amounts[index] ?? "").trim()
    if (names.length === 1 && !name && !value) return
    const amount = positive(value)
    if (!name) errors["serving_name_" + index] = "Name this serving."
    else if (seen.has(name.toLowerCase()))
      errors["serving_name_" + index] = "Use a different name for each serving."
    if (!amount)
      errors[key + "_" + index] = volume
        ? "Enter a positive volume in millilitres."
        : "Enter a positive weight in grams."
    if (name && amount) sizes.push(volume ? { name, millilitres: amount } : { name, grams: amount })
    seen.add(name.toLowerCase())
  })
  return sizes
}
