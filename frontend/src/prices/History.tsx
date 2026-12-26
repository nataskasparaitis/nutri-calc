import { ChartLine } from "lucide-react"
import { displayName } from "../foods/displayName"
import { useState } from "react"
import { useAccount } from "../auth/session"
import { useRead } from "../api/client"
import { Failure } from "../api/Failure"
import { Loading, Button, Dialog } from "../ui/controls"
import { euro, pack, conditions, when, type Listing, type Price, type Quote } from "./format"
import { useMarket, label, type Store } from "./market"

type Reading = { date: string; price: Price; same_pack: boolean; total_cents: number | null }
type Trend = {
  history: Reading[]
  previous_low_cents: number | null
  current: Quote | null
  missing_dates: string[]
  sparse: boolean
}
function TrendView({ listing, packs }: { listing: Listing; packs: number }) {
  const { eligibility, terms } = useMarket()
  eligibility.set("packs", String(packs))
  const result = useRead<Trend>(
    useAccount().id,
    "store_items/" + listing.id + "/trend?" + eligibility,
    true,
    0,
  )
  if (result.error) return <Failure error={result.error} retry={result.refetch} />
  if (!result.data) return <Loading />
  const { current, history, previous_low_cents: low, missing_dates: gaps, sparse } = result.data
  const diff = current && low != null ? current.total_cents - low : null
  const ceiling = Math.max(1, ...history.map((r) => (r.same_pack ? (r.total_cents ?? 0) : 0)))
  const daily = new Map<string, Reading>()
  for (const row of history) if (!daily.has(row.date)) daily.set(row.date, row)
  const days = [...new Set([...daily.keys(), ...gaps])].sort()
  return (
    <>
      <small>
        {displayName(listing.original_name, listing)} · {packs} × {pack(listing)} · {terms}
      </small>
      <p>
        Current <strong>{euro(current?.total_cents)}</strong> · Previous 30-day low{" "}
        <strong>{euro(low)}</strong>
      </p>
      {diff !== null && (
        <strong>
          {diff === 0
            ? "Matches the previous low"
            : euro(Math.abs(diff)) + (diff > 0 ? " above" : " below") + " the previous low"}
        </strong>
      )}
      {sparse && <p>Limited history for this pack. Discounts depend on your cards and coupons.</p>}
      <div className="trend" aria-hidden="true">
        {days.map((d) => {
          const r = daily.get(d)
          return (
            <span
              key={d}
              style={{
                height:
                  r?.same_pack && r.total_cents != null
                    ? Math.max(3, (100 * r.total_cents) / ceiling) + "%"
                    : "0",
              }}
            />
          )
        })}
      </div>
      <small>Latest reading each day, oldest first. Gaps mean no comparable price.</small>
      <table className="readings">
        <caption>Recorded prices · Vilnius dates</caption>
        <thead>
          <tr>
            <th>Date</th>
            <th>Total and terms</th>
          </tr>
        </thead>
        <tbody>
          {history.map((r) => (
            <tr key={r.price.id}>
              <td>{r.date}</td>
              <td>
                {r.same_pack ? euro(r.total_cents) : "Different pack"}
                <small>
                  {conditions(r.price)}
                  {r.price.valid_from && " From " + when(r.price.valid_from)}
                  {r.price.valid_until && " Until " + when(r.price.valid_until)}
                </small>
              </td>
            </tr>
          ))}
        </tbody>
      </table>
      {gaps.length > 0 && (
        <details>
          <summary>Days without observations · {gaps.length}</summary>
          {gaps.join(", ")}
        </details>
      )}
    </>
  )
}
export function History({
  listing,
  store,
  packs = 1,
}: {
  listing: Listing
  store: Store
  packs?: number
}) {
  const [open, show] = useState(false)
  return (
    <>
      <Button icon={ChartLine} className="plain" onClick={() => show(true)}>
        Price history
      </Button>
      {open && (
        <Dialog title={label(store)} close={() => show(false)}>
          <div className="stack">
            <TrendView listing={listing} packs={packs} />
          </div>
        </Dialog>
      )}
    </>
  )
}
