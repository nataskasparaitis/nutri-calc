import { externalImage } from "../api/external"
import { barcodeError } from "./barcodeCheck"
import { keys } from "../diary/model"
import { positive, decimal } from "./food"
export function attributes(input: FormData) {
  const read = (key: string) => String(input.get(key) ?? "").trim()
  const errors: Record<string, string> = {}
  const fields: Record<string, string | number | null> = {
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
  if (input.has("remove_serving")) {
    fields.serving_name = null
    fields.serving_grams = null
  } else if (read("serving_name") || read("serving_grams")) {
    fields.serving_name = read("serving_name")
    fields.serving_grams = positive(read("serving_grams"))
    if (!fields.serving_name) errors.serving_name = "Name this serving."
    if (!fields.serving_grams) errors.serving_grams = "Enter a positive weight in grams."
  }
  const volume = read("label_unit") === "ml"
  for (const k of keys) {
    const key = k + (volume ? "_per_100ml" : "_per_100g")
    if (input.has("label_unit")) fields[k + (volume ? "_per_100g" : "_per_100ml")] = null
    const text = read(key)
    const value = decimal(text)
    const max = k === "calories" ? 999.99 : 100
    if (text && (value === null || value > max))
      errors[key] = "Enter 0 to " + max + " with up to two decimals."
    fields[key] = value
  }
  return { errors, fields }
}
