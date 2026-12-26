import type { Store } from "./market"
export type Pack = {
  package_weight_grams?: number
  package_count?: number
  package_volume_ml?: number
}
export type Listing = Pack & {
  id: number
  item_id: number
  store_id: number
  external_id: string
  original_name: string
  source_url: string
  barcode?: string
}
export type Conditions = {
  loyalty?: string
  coupon?: string
  buy?: number
  pay?: number
  limit_packs?: number
  store_terms?: string
}
export type Price = Conditions & {
  id: number
  available: boolean
  checked_at: string
  price_cents: number | null
  discount_price_cents: number | null
  advertised_price_cents: number | null
  valid_from?: string
  valid_until?: string
}
export type Quote = {
  total_cents: number
  packs: number
  savings_cents: number | null
  promotion: boolean
  conditions: Conditions
  checked_at: string
  valid_until?: string
}
export type Offer = {
  eur_per_100g_protein?: number
  brand?: string
  protein_per_100g?: number | null
  listing: Listing
  quote: Quote
  store: Store
  eur_per: Record<string, number>
}
export const euro = (n?: number | null) => (n == null ? "Unknown" : "€" + (n / 100).toFixed(2))
export const cents = (s: string) =>
  /^\d{1,7}([.,]\d{1,2})?$/.test(s) && Number(s.replace(",", ".")) <= 1000000
    ? Math.round(Number(s.replace(",", ".")) * 100)
    : null
function measure(value: number | undefined, small: string, large: string) {
  if (!value) return null
  // Package amounts have two decimal places in the base unit.
  return value < 1000 ? value + " " + small : Math.round(value * 100) / 100000 + " " + large
}

export const pack = (p: Pack, fallback = "Pack size unknown") =>
  [
    measure(p.package_weight_grams, "g", "kg"),
    measure(p.package_volume_ml, "ml", "L"),
    p.package_count && p.package_count + " pcs",
  ]
    .filter(Boolean)
    .join(" · ") || fallback
export const when = (date: string) =>
  new Date(date).toLocaleString("en-GB", { dateStyle: "medium", timeStyle: "short" })
export const conditions = (c: Conditions) =>
  [
    c.loyalty && "Card: " + c.loyalty,
    c.coupon && "Coupon: " + c.coupon,
    c.buy && "Buy " + c.buy + ", pay for " + c.pay,
    c.limit_packs && "Limit " + c.limit_packs,
    c.store_terms,
  ]
    .filter(Boolean)
    .join(" · ")
