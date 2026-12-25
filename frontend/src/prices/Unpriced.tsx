import { History } from "./History"
import { useState } from "react"
import { useAccount } from "../auth/session"
import { Failure } from "../api/Failure"
import { useRead, type Page } from "../api/client"
import { Pager } from "../ui/Pager"
import { Loading } from "../ui/controls"
import { type Listing, type Price, when, conditions } from "./format"
import { label, useMarket } from "./market"

export function reason(last?: Price, now = Date.now()) {
  if (!last) return "No price recorded"
  if (!last.available) return "Unavailable"
  if (Date.parse(last.checked_at) < now - 48 * 3600000) return "Stale price"
  if (last.valid_until && Date.parse(last.valid_until) <= now) return "Promotion ended"
  if (last.valid_from && Date.parse(last.valid_from) > now) return "Promotion hasn’t started"
  return conditions(last) ? "Check eligibility · " + conditions(last) : "No verified price"
}
function Last({ listing }: { listing: Listing }) {
  const result = useRead<{ prices: Price[] }>(
    useAccount().id,
    "store_items/" + listing.id + "/prices?per_page=1",
  )
  const last = result.data?.prices[0]
  if (result.error) return <Failure error={result.error} retry={result.refetch} />
  if (!result.data) return <Loading />
  return (
    <small>
      {reason(last)}
      {last && " · Checked " + when(last.checked_at)}
    </small>
  )
}
export function Unpriced({ id, missing }: { id: number; missing: number[] }) {
  const { selected } = useMarket()
  const [page, select] = useState(1)
  const result = useRead<{ listings: Listing[]; pagination: Page }>(
    useAccount().id,
    "store_items?item_id=" + id + "&page=" + page,
  )
  if (result.error) return <Failure error={result.error} retry={result.refetch} />
  if (!result.data) return <Loading />
  const { listings, pagination } = result.data
  return (
    <section className="card stack">
      <h2>Without a current price</h2>
      {selected
        .filter((s) => missing.includes(s.id))
        .map((s) => {
          const matches = listings.filter((l) => l.store_id === s.id)
          if (!matches.length && pagination.total_pages > 1) return null
          return (
            <div key={s.id}>
              <strong>{label(s)}</strong>
              <br />
              {matches.length ? (
                matches.map((l) => (
                  <div key={l.id}>
                    <Last listing={l} />
                    <History listing={l} store={s} />
                  </div>
                ))
              ) : (
                <small>No listing tracked</small>
              )}
            </div>
          )
        })}
      <Pager page={pagination} select={select} />
    </section>
  )
}
