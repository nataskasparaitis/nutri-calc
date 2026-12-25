import type { Offer } from "./format"
import { OfferDetails } from "./OfferDetails"

export function Ranked({ offers, alternatives }: { alternatives?: boolean; offers: Offer[] }) {
  const comparable = !alternatives && new Set(offers.map((o) => o.store.id)).size > 1
  const best = offers[0]?.quote.total_cents
  const tie =
    new Set(offers.filter((o) => o.quote.total_cents === best).map((o) => o.store.id)).size > 1
  if (!offers.length) return null
  return (
    <div role="table" aria-label="Current prices" className="offer-table">
      <div role="row" className="offer offer-head">
        {["Store & pack", "Price", "Conditions & source"].map((h) => (
          <strong key={h} role="columnheader">
            {h}
          </strong>
        ))}
      </div>
      {offers.map((o) => (
        <div role="row" className="card offer" key={o.listing.id}>
          <OfferDetails
            row={o}
            winner={
              comparable && o.quote.total_cents === best
                ? tie
                  ? "Joint lowest among checked offers"
                  : "Cheapest among checked offers"
                : undefined
            }
          />
        </div>
      ))}
    </div>
  )
}
