import { Link, useLocation, useParams } from "react-router-dom"
import { useRead } from "../api/client"
import { useAccount } from "../auth/session"
import { Failure } from "../api/Failure"
import { Loading, Empty } from "../ui/controls"
import type { Food } from "../foods/food"
import { MarketSettings } from "./Preferences"
import { useMarket } from "./market"
import { pack, type Offer } from "./format"
import { OfferDetails } from "./OfferDetails"
import { Unpriced } from "./Unpriced"

type Comparison = { offers: Offer[]; missing_store_ids: number[] }
export function ProductPrices() {
  const id = Number(useParams().id)
  const { search } = useLocation()
  const { id: user } = useAccount()
  const valid = Number.isSafeInteger(id) && id > 0
  const product = useRead<{ item: Food }>(user, "items/" + id, valid)
  const { includes, selected, terms, eligibility, source } = useMarket()
  const result = useRead<Comparison>(
    user,
    "items/" + id + "/offers?" + eligibility,
    valid && !!selected.length,
    0,
    60000,
  )
  if (!valid) return <Empty title="Food not found" />
  if (product.error) return <Failure error={product.error} retry={product.refetch} />
  if (!product.data) return <Loading />
  const food = product.data.item
  const offers = result.data?.offers.filter((o) => includes(o.store)) ?? []
  const missing = selected
    .filter((s) => result.data?.missing_store_ids.includes(s.id))
    .map((s) => s.id)
  return (
    <div className="stack">
      <Link to={"/foods/" + id + search}>Back to food</Link>
      <div>
        <h1>{food.name}</h1>
        <p>
          {pack(food)} · {terms}
        </p>
      </div>
      <MarketSettings />
      {source.error ? (
        <Failure error={source.error} retry={source.refetch} />
      ) : !source.data ? (
        <Loading />
      ) : !selected.length ? (
        <p>Select a store to see prices.</p>
      ) : result.error ? (
        <Failure error={result.error} retry={result.refetch} />
      ) : !result.data ? (
        <Loading />
      ) : (
        <>
          {!offers.length && <p role="status">No current prices for these choices.</p>}
          {offers.map((o) => (
            <article key={o.listing.id} className="card offer">
              <OfferDetails row={o} />
            </article>
          ))}
          {!!missing.length && <Unpriced id={id} missing={missing} />}
        </>
      )}
    </div>
  )
}
