import { externalImage } from "../api/external"
import { barcodeError } from "./barcodeCheck"
import { keys } from "../diary/model"
import { positive, decimal } from "./food"
export function attributes(input: FormData) {
  const read = (key: string) => String(input.get(key) ?? "").trim()
  const errors: Record<string, string> = {}
  const fields: Record<string, string | number | null> = {
    name: read("name"),
    barcode: read("barcode") || null,
    image_url: read("image_url") || null,
  }
  if (!fields.name) errors.name = "Enter a name."
  if (fields.image_url && !externalImage(String(fields.image_url)))
    errors.image_url = "Use an HTTPS address without credentials."
  const invalid = fields.barcode && barcodeError(String(fields.barcode))
  if (invalid) errors.barcode = invalid
  if (input.has("package_weight_grams")) {
    const raw = read("package_weight_grams")
    const weight = Number(raw.replace(",", "."))
    if (raw && (!/^\d{1,7}([.,]\d{1,2})?$/.test(raw) || weight <= 0))
      errors.package_weight_grams = "Enter a positive weight with up to two decimals."
    fields.package_weight_grams = raw ? weight : null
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
  for (const k of keys) {
    const key = k + "_per_100g"
    const text = read(key)
    const value = decimal(text)
    const max = k === "calories" ? 999.99 : 100
    if (text && (value === null || value > max))
      errors[key] = "Enter 0 to " + max + " with up to two decimals."
    fields[key] = value
  }
  return { errors, fields }
}
