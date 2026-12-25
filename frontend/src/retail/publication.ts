import type { Food } from "../foods/food"
import type { Price } from "../prices/format"
import { api } from "../api/client"
export type Proposal = Partial<Food> & {
  name: string
  external_id: string
  source_url?: string
  price?: Price
  excluded?: string
  brand?: string
  variant?: string
}
export type Row = {
  id: number
  url: string
  state: string
  proposal: Proposal | null
  revision: number | null
  linked_item_id: number | null
  evidence?: {
    matched_id: number | null
    conflicts: string[]
    candidates: { id: number; name: string }[]
  }
}
export type Selection = {
  id: number
  revision: number | null
  item_id?: number
  corrections: Record<string, string | number | null>
}
export async function publish(path: string, choices: Selection[]) {
  const approved = []
  const results: { id: number; status: string }[] = []
  for (const choice of choices) {
    const { id, revision, item_id, corrections } = choice
    try {
      const receipt = await api<{ revision: number }>("listing_reviews", {
        method: "POST",
        body: { row_id: id, revision, item_id, decision: item_id ? "link" : "separate" },
      })
      approved.push({ id, revision: receipt.revision, corrections })
    } catch {
      results.push({ id, status: "failed" })
    }
  }
  if (approved.length) {
    const confirmed = await api<{ results: typeof results }>(path + "/confirm", {
      method: "POST",
      body: { rows: approved },
      timeout: 60000,
    })
    results.push(...confirmed.results)
  }
  return results
}
