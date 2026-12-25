import { useState } from "react"
import { cache, useRead, useWrite, type Page } from "../api/client"
import { useAccount } from "../auth/session"
import { Failure } from "../api/Failure"
import { Button, Field, Loading, Dialog } from "../ui/controls"
import { label, useMarket } from "./market"
import { pack, conditions, cents, euro, when, type Listing, type Price } from "./format"
import { Pager } from "../ui/Pager"

function Observation({ path, price, close }: { path: string; price?: Price; close: () => void }) {
  const initial = price?.price_cents
  const [normal, set] = useState(initial == null ? "" : (initial / 100).toFixed(2))
  const offer = price?.discount_price_cents ?? price?.advertised_price_cents
  const [sale, discount] = useState(offer == null ? "" : (offer / 100).toFixed(2))
  const [keep, toggle] = useState(
    !!(price && (conditions(price) || price.valid_from || price.valid_until)),
  )
  const save = useWrite(path, "POST", () => {
    void cache.invalidateQueries()
    close()
  })
  const value = cents(normal),
    reduced = cents(sale)
  const badSale = !!sale && (reduced == null || (value != null && reduced >= value))
  const invalid = !!normal && value == null
  const blocked =
    invalid || badSale || (!normal && !sale) || save.isPending || save.error?.uncertain
  const terms =
    keep && price
      ? {
          loyalty: price.loyalty,
          coupon: price.coupon,
          buy: price.buy,
          pay: price.pay,
          limit_packs: price.limit_packs,
          store_terms: price.store_terms,
          valid_from: price.valid_from ?? undefined,
          valid_until: price.valid_until ?? undefined,
        }
      : {}
  const active =
    (!terms.valid_from || Date.parse(terms.valid_from) <= Date.now()) &&
    (!terms.valid_until || Date.parse(terms.valid_until) > Date.now())
  return (
    <form
      className="stack"
      onSubmit={(e) => {
        e.preventDefault()
        if (!blocked && !(keep && terms.buy && sale))
          save.mutate({
            ...terms,
            available: true,
            price_cents: value,
            discount_price_cents: value == null ? null : reduced,
            advertised_price_cents: value == null ? reduced : null,
          })
      }}
    >
      {price && (
        <small>
          Checked {when(price.checked_at)}
          {!price.available && " · Unavailable"}
        </small>
      )}
      <div className="pair">
        <Field
          label="Regular price (€)"
          inputMode="decimal"
          value={normal}
          onChange={(e) => set(e.target.value)}
          error={invalid ? "Use up to two decimals, from 0 to 1,000,000." : undefined}
        />
        <Field
          label="Discount price (€)"
          inputMode="decimal"
          value={sale}
          onChange={(e) => discount(e.target.value)}
          error={badSale ? "Enter a lower price with up to two decimals." : undefined}
        />
      </div>
      <small>
        Leave unknown prices blank. Clear the discount to remove it. Enter only the offer if the
        regular price is unknown.
      </small>
      {price && !!(conditions(price) || price.valid_from || price.valid_until) && (
        <label className="row">
          <input
            className="use-label"
            type="checkbox"
            checked={keep}
            onChange={(e) => toggle(e.target.checked)}
          />
          Keep terms · {conditions(price)} {price.valid_from && "from " + when(price.valid_from)}{" "}
          {price.valid_until && "until " + when(price.valid_until)}
        </label>
      )}
      {!invalid && !badSale && (
        <strong role="status">
          {keep && active ? "If eligible" : "Per pack"} ·{" "}
          {euro(active ? (reduced ?? value) : value)}
          {!active && " · Offer inactive"}
        </strong>
      )}
      {keep && terms.buy && sale && (
        <small className="error">Remove the multi-buy terms before setting a discount price.</small>
      )}
      <Failure error={save.error} />
      <Button type="submit" disabled={blocked || !!(keep && terms.buy && sale)}>
        Confirm available &amp; save
      </Button>
    </form>
  )
}

function EditPrice({ listing, close }: { listing: Listing; close: () => void }) {
  const path = "store_items/" + listing.id + "/prices"
  const result = useRead<{ prices: Price[] }>(useAccount().id, path + "?per_page=1", true, 0)
  if (result.error) return <Failure error={result.error} retry={result.refetch} />
  if (!result.data) return <Loading />
  return <Observation path={path} price={result.data.prices[0]} close={close} />
}

export function StoreEditor({ id, close }: { id: number; close: () => void }) {
  const { all, source } = useMarket()
  const [page, select] = useState(1)
  const [current, choose] = useState<Listing>()
  const result = useRead<{ listings: Listing[]; pagination: Page }>(
    useAccount().id,
    "store_items?item_id=" + id + "&page=" + page,
  )
  return (
    <Dialog title="Store prices" close={close}>
      <div className="stack">
        {source.error ? (
          <Failure error={source.error} retry={source.refetch} />
        ) : result.error ? (
          <Failure error={result.error} retry={result.refetch} />
        ) : !result.data || !source.data ? (
          <Loading />
        ) : (
          <>
            <label className="field">
              Store listing
              <select
                value={current?.id ?? ""}
                onChange={(e) => choose(result.data.listings.find((l) => l.id === +e.target.value))}
              >
                <option value="">Choose a listing</option>
                {result.data.listings.map((l) => {
                  const s = all.find((s) => s.id === l.store_id)
                  return (
                    s && (
                      <option key={l.id} value={l.id}>
                        {label(s)} · {pack(l)} · {l.external_id}
                      </option>
                    )
                  )
                })}
              </select>
            </label>
            {!result.data.listings.length && (
              <p>No linked listings yet. Import this product first.</p>
            )}
            <Pager
              page={result.data.pagination}
              select={(n) => {
                choose(undefined)
                select(n)
              }}
            />
            {current && (
              <>
                <strong>{current.original_name}</strong>
                <EditPrice key={current.id} listing={current} close={close} />
              </>
            )}
          </>
        )}
      </div>
    </Dialog>
  )
}
