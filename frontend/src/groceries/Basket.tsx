import { ShoppingBasket } from "lucide-react"
import { useState } from "react"
import { useAccount } from "../auth/session"
import { useRead } from "../api/client"
import { Failure } from "../api/Failure"
import { Button, Loading, Dialog } from "../ui/controls"
import { MarketSettings } from "../prices/Preferences"
import { label, useMarket, type Store } from "../prices/market"
import { euro, conditions, pack, type Pack, type Quote } from "../prices/format"
type Purchase = Quote & {
  listing_id: number
  name: string
  pack: Pack
  eur_per: Record<string, number>
}
type BasketQuote = {
  store: Store
  total_cents: number | null
  missing_ids: number[]
  purchases: Purchase[]
}
type BasketData = {
  split?: Split
  ranked: BasketQuote[]
  incomplete: BasketQuote[]
  lines: { name: string; id: number; quantity: string; unit: string }[]
}

type Split = {
  total_cents: number | null
  missing_ids: number[]
  savings_cents?: number | null
  stores?: Record<string, Purchase[]>
}
function Plan({ split, lines }: { split: Split; lines: BasketData["lines"] }) {
  const { all } = useMarket()
  const stops = Object.entries(split.stores ?? {})
  if (split.total_cents == null)
    return (
      <p>
        No complete plan. Missing{" "}
        {lines
          .filter((l) => split.missing_ids.includes(l.id))
          .map((l) => l.name)
          .join(", ")}
        .
      </p>
    )
  return (
    <section className="card stack">
      <h3>Shopping plan · {euro(split.total_cents)}</h3>
      <p>
        {stops.length} {stops.length === 1 ? "stop" : "stops"} ·{" "}
        {split.savings_cents == null
          ? "No complete single-store basket to compare"
          : split.savings_cents === 0
            ? "No savings. One stop is enough."
            : "Save " + euro(split.savings_cents) + " against the cheapest complete basket."}
      </p>
      {stops.map(([id, items]) => {
        const store = all.find((s) => s.id === Number(id))
        return (
          <div key={id}>
            <h3>
              {store ? label(store) : "Store " + id} ·{" "}
              {euro(items.reduce((sum, i) => sum + i.total_cents, 0))}
            </h3>
            <Purchases items={items} />
          </div>
        )
      })}
    </section>
  )
}
function Purchases({ items }: { items: Purchase[] }) {
  return (
    <>
      {items.map((i) => (
        <div key={i.listing_id}>
          <strong>
            {i.packs} × {i.name} · {euro(i.total_cents)}
          </strong>
          <p>
            {pack(i.pack)} · {euro(i.total_cents / i.packs)} / pack{" "}
            {Object.entries(i.eur_per).map(([k, v]) => (
              <span key={k}>
                {" "}
                · {euro(v * 100)} / {k}
              </span>
            ))}
          </p>
          <small>
            {i.promotion && "Offer applied · "}
            {conditions(i.conditions)}
          </small>
        </div>
      ))}
    </>
  )
}
function Quotes({ data }: { data: BasketData }) {
  const { ranked, incomplete, lines } = data
  const lowest = ranked[0]?.total_cents
  const tied = ranked.filter((r) => r.total_cents === lowest).length > 1
  if (!lines.length) return <p>No unchecked items.</p>
  return (
    <>
      {!data.split && lowest != null && ranked[0] && (
        <div className="card stack basket-best">
          <h3>
            {euro(lowest)} · {tied ? "Best single-store price" : label(ranked[0].store)}
          </h3>
          <span>
            Full coverage · {ranked.length} of {ranked.length + incomplete.length} stores
          </span>
        </div>
      )}
      {data.split && <Plan split={data.split} lines={lines} />}
      <p>
        Whole packs for {lines.length} unchecked {lines.length === 1 ? "line" : "lines"}. Delivery
        and travel excluded.
      </p>
      {!ranked.length && (
        <p>
          No store covers the full list. Check missing items and links before comparing subtotals.
        </p>
      )}
      {[...ranked, ...incomplete].map((q) => (
        <details className="card" key={q.store.id}>
          <summary>
            {label(q.store)} · {q.total_cents == null ? "Incomplete" : euro(q.total_cents)}{" "}
            {q.total_cents === lowest && (tied ? "· Joint lowest" : "· Lowest complete")}
          </summary>
          <div className="stack">
            {q.total_cents == null && (
              <strong>
                Partial subtotal · {euro(q.purchases.reduce((n, r) => n + r.total_cents, 0))}
              </strong>
            )}
            <Purchases items={q.purchases} />
            {lines.map((l) => (
              <small key={l.id}>
                {q.missing_ids.includes(l.id) ? "Missing" : "Requested"} · {l.name}
                {l.quantity &&
                  " · " +
                    Number(l.quantity) +
                    " " +
                    (Number(l.quantity) === 1 ? l.unit.replace(/s$/, "") : l.unit)}
              </small>
            ))}
          </div>
        </details>
      ))}
    </>
  )
}
type Props = { path: string; revision?: string }
function Estimate({ path, revision }: Props) {
  const { selected, eligibility, source, terms } = useMarket()
  const [split, set] = useState(false)
  if (split) eligibility.set("split", "true")
  const allowed = selected.length > 0 && selected.length <= 12
  eligibility.set("store_ids", selected.map((s) => s.id).join(","))
  const result = useRead<BasketData>(
    useAccount().id,
    path + "/basket?" + eligibility,
    allowed,
    0,
    // Reprice periodically even when nobody edits the list. Offers can expire independently.
    60000,
    revision,
  )
  return (
    <section className="stack basket-options">
      <MarketSettings />
      <div className="row wrap spread">
        <small>{terms}</small>
        <Button className="soft" aria-pressed={split} onClick={() => set(!split)}>
          {split ? "Single store only" : "Compare split plan"}
        </Button>
      </div>
      {source.error ? (
        <Failure error={source.error} retry={source.refetch} />
      ) : !source.data ? (
        <Loading />
      ) : !allowed ? (
        <p>Select between one and twelve stores.</p>
      ) : result.error ? (
        <Failure error={result.error} retry={result.refetch} />
      ) : !result.data ? (
        <Loading />
      ) : (
        <Quotes data={result.data} />
      )}
    </section>
  )
}
export function Basket({ path, revision }: Props) {
  const [open, show] = useState(false)
  return (
    <>
      <Button
        icon={ShoppingBasket}
        className="soft"
        aria-haspopup="dialog"
        onClick={() => show(!open)}
      >
        {open ? "Hide basket" : "Compare basket"}
      </Button>
      {open && (
        <Dialog title="Compare basket" close={() => show(false)}>
          <Estimate path={path} revision={revision} />
          <Button className="plain" onClick={() => show(false)}>
            Back to checklist
          </Button>
        </Dialog>
      )}
    </>
  )
}
