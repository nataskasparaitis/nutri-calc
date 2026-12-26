export const tasks = {
  import: "New products",
  refresh_prices: "Prices",
  find_nutrition: "Other shops & Open Food Facts",
  recover_nutrition: "Missing nutrition",
  refresh_products: "Product details",
} as const

export type Operation = keyof typeof tasks
export type Run = {
  id: number
  source: string
  operation: Operation
  dry_run: boolean
  state: "queued" | "running" | "paused" | "cancelled" | "completed"
  updated_at?: string
  failure: string | null
  discovered: boolean
  total: number
  done: number
  counts: Record<string, number>
  eta_seconds: number | null
  resumable: boolean
}

export const live = (r: Run) => r.state === "queued" || r.state === "running"
export const open = (r: Run) => live(r) || r.state === "paused"
export const number = (n: number) => n.toLocaleString("en-GB")
export const duration = (seconds: number) => {
  const minutes = Math.ceil(seconds / 60)
  return minutes < 60
    ? minutes + " min"
    : Math.floor(minutes / 60) + " h " + (minutes % 60) + " min"
}

export function storeName(source: string) {
  if (source === "lastmile") return "IKI via LastMile"
  if (source === "iki") return "IKI in store"
  return source.charAt(0).toUpperCase() + source.slice(1)
}

export const reasons: Record<string, string> = {
  incomplete: "Some requests failed after retries. Resume to retry only those listings.",
  retailer_blocked: "The store refused requests. Wait before resuming.",
  worker_error: "The worker stopped. Check the server logs before resuming.",
  discovery_failed: "The store index could not be read. Resume to try again.",
  permission_changed: "The store or administrator is no longer available.",
}
