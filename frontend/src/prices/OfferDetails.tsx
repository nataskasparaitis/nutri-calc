import { History } from "./History"
import { displayName } from "../foods/displayName"
import type { ReactNode } from "react"
import { label } from "./market"
import { euro, conditions, when, pack, type Offer } from "./format"
import "./prices.css"

export function Source({ url }: { url?: string }) {
  return url && /^https:\/\//i.test(url) ? (
    <a href={url} target="_blank" rel="noreferrer">
      Store page ↗
    </a>
  ) : null
}
export function OfferDetails({
  row,
  children,
  winner,
}: {
  winner?: string
  row: Offer
  children?: ReactNode
}) {
  const { quote: q, listing, eur_per } = row
  const details = conditions(q.conditions)
  const ended = q.valid_until && Date.parse(q.valid_until) <= Date.now()
  const savings = q.savings_cents
  return (
    <>
      <div role="cell" className="offer-main">
        {winner && <b className="lowest">{winner}</b>}
        <strong>{label(row.store)}</strong>
        {row.brand && (
          <span>
            {row.brand} ·{" "}
            {row.protein_per_100g == null
              ? "Protein unknown"
              : row.protein_per_100g + " g protein / 100 g"}
          </span>
        )}
        <span>
          {displayName(listing.original_name, listing)} · {pack(listing)}
        </span>
      </div>
      <div role="cell" className="offer-cost">
        {row.eur_per_100g_protein != null && (
          <b className="lowest">{euro(row.eur_per_100g_protein * 100)} / 100 g protein</b>
        )}
        <strong>
          {euro(q.total_cents)} {q.packs === 1 ? "per pack" : "for " + q.packs + " packs"}
        </strong>
        {q.promotion && (
          <span className="deal">
            Offer {savings != null && savings > 0 && <>· usually {euro(q.total_cents + savings)}</>}
          </span>
        )}
        {q.packs > 1 && <small>Average {euro(q.total_cents / q.packs)} per pack</small>}
        {Object.entries(eur_per).map(([unit, value]) => (
          <span key={unit}>
            {euro(value * 100)} / {unit}
          </span>
        ))}
        {!Object.keys(eur_per).length && <small>Unit price unknown</small>}
      </div>
      <div role="cell" className="offer-info">
        {details && !ended && (
          <span>
            {q.promotion ? "Applied" : "Offer terms"} · {details}
          </span>
        )}
        {q.valid_until && !ended && <small>Offer ends {when(q.valid_until)}</small>}
        <small>Checked {when(q.checked_at)}</small>
        <Source url={listing.source_url} />
        <History listing={listing} store={row.store} packs={q.packs} />
        {children}
      </div>
    </>
  )
}
