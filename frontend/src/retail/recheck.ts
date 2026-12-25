import { api } from "../api/client"
import type { Listing, Price } from "../prices/format"
export type Observation = Listing & {
  price: Price | null
  failure: string | null
  failed_at: string | null
}
export type Outcome = "Changed" | "Unchanged" | "Failed"
function values(price?: Price | null) {
  if (!price) return null
  return JSON.stringify([
    price.price_cents,
    price.discount_price_cents,
    price.advertised_price_cents,
    price.available,
    price.valid_until,
    price.valid_from,
    price.buy,
    price.pay,
    price.loyalty,
    price.coupon,
    price.store_terms,
    price.limit_packs,
  ])
}
export async function recheck(row: Observation, signal: AbortSignal): Promise<Outcome> {
  const path = "store_items/" + row.id
  try {
    const result = await api<{ outcome: string }>(path + "/refresh", {
      method: "POST",
      body: { store_id: row.store_id },
      signal,
      timeout: 45000,
    })
    if (result.outcome !== "verified") return "Failed"
    const { prices } = await api<{ prices: Price[] }>(path + "/prices?per_page=1", { signal })
    if (!prices.length) return "Failed"
    return values(prices[0]) === values(row.price) ? "Unchanged" : "Changed"
  } catch {
    return "Failed"
  }
}
