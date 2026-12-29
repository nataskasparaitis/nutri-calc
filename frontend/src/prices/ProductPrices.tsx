import { ArrowLeft, ArrowLeftRight } from "lucide-react"
import { WatchButton } from "./WatchForm"
import { Alternatives } from "./Alternatives"
import { FoodPhoto } from "../foods/FoodPhoto"
import { Button } from "../ui/controls"
import { useState } from "react"
import { Field } from "../ui/controls"
import { Link, useLocation, useParams } from "react-router-dom"
import { useRead } from "../api/client"
import { useAccount } from "../auth/session"
import { Failure } from "../api/Failure"
import { Loading, Empty } from "../ui/controls"
import type { Food } from "../foods/food"
import { MarketSettings } from "./Preferences"
import { useMarket } from "./market"
import { pack, type Offer } from "./format"
import { Ranked } from "./Ranked"
import { Unpriced } from "./Unpriced"

type Comparison = { offers: Offer[]; missing_store_ids: number[] }
export function ProductPrices() {
  const id = Number(useParams().id)
  const { search, state } = useLocation()
  const { id: user } = useAccount()
  const valid = Number.isSafeInteger(id) && id > 0
  const product = useRead<{ item: Food }>(user, "items/" + id, valid)
  const { includes, selected, terms, eligibility, source } = useMarket()
  const [similar, switchMode] = useState(false)
  const [packs, set] = useState("1")
  const correct = /^[1-9]\d{0,3}$/.test(packs)
  if (correct) eligibility.set("packs", packs)
  const result = useRead<Comparison>(
    user,
    "items/" + id + "/offers?" + eligibility,
    valid && !similar && correct && !!selected.length,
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
    <div className="stack product-prices">
      <Link
        className="icon-link"
        state={state?.origin || state?.fromStores ? state : null}
        to={state?.fromStores ? "/prices" + search : "/foods/" + id + search}
      >
        <ArrowLeft aria-hidden="true" size={18} />
        {state?.fromStores ? "Back to stores" : "Back to food"}
      </Link>
      <div className="row product-summary">
        <FoodPhoto source={food.image_url} size="medium" />
        <div>
          <h1>{food.name}</h1>
          <p>
            {pack(food)} · {terms}
          </p>
        </div>
      </div>
      <div className="offer-layout">
        <div className="stack offer-controls">
          <div className="row wrap price-tools">
            {!similar && <WatchButton target={food} />}
            <Button
              icon={ArrowLeftRight}
              className={similar ? "soft" : "plain"}
              aria-pressed={similar}
              onClick={() => switchMode(!similar)}
            >
              {similar ? "Show exact product" : "Compare alternatives"}
            </Button>
          </div>
          <div className="market-grid">
            <Field
              label="Number of packs"
              inputMode="numeric"
              value={packs}
              onChange={(e) => set(e.target.value)}
              error={!correct ? "Enter 1 to 9999 whole packs." : undefined}
            />
            <MarketSettings />
          </div>
        </div>
        <div className="stack offer-results">
          {!correct ? null : source.error ? (
            <Failure error={source.error} retry={source.refetch} />
          ) : !source.data ? (
            <Loading />
          ) : !selected.length ? (
            <p>Select a store to see prices.</p>
          ) : similar ? (
            <Alternatives key={id} id={id} packs={packs} />
          ) : result.error ? (
            <Failure error={result.error} retry={result.refetch} />
          ) : !result.data ? (
            <Loading />
          ) : (
            <>
              {!offers.length && <p role="status">No current prices for these choices.</p>}
              <Ranked offers={offers} />
              {!!missing.length && <Unpriced id={id} missing={missing} />}
            </>
          )}
        </div>
      </div>
    </div>
  )
}
