import type { Food } from "../foods/food"
import type { Price } from "../prices/format"
import { api } from "../api/client"
export type Proposal = Partial<Food> & {
  unverified_label?: Record<string, number>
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
  const rows = choices.map(({ id, revision, item_id, corrections }) => ({
    id,
    revision,
    item_id,
    corrections,
    decision: item_id ? "link" : "separate",
  }))
  const response = await api<{ results: { id: number; status: string }[] }>(path + "/confirm", {
    method: "POST",
    body: { rows },
    timeout: 60000,
  })
  return response.results
}
