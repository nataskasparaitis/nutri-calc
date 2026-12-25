import { useState } from "react"
import { useRead } from "../api/client"
import { useAccount } from "../auth/session"
import { Failure } from "../api/Failure"
import { Button, Loading } from "../ui/controls"
import { MarketSettings } from "../prices/Preferences"
import { label, useMarket, type Store } from "../prices/market"
import { euro, type Offer } from "../prices/format"
import { recipesPath } from "./model"

type Estimate = {
  store: Store
  total_cents: number | null
  subtotal_cents: number
  complete: boolean
  missing_item_ids: number[]
  ingredients: (Offer & { grams: number; cost_cents: number })[]
  portion_costs: {
    weight_grams: number
    requested_grams: number | null
    cents: { per_100g: number | null; serving: number | null; requested: number | null }
  }
}
function Missing({ id }: { id: number }) {
  const result = useRead<{ item: { name: string } }>(useAccount().id, "items/" + id)
  return (
    <small>
      {result.data?.item.name ?? "Ingredient #" + id} · Price or package weight unavailable
    </small>
  )
}
function Breakdown({ cost }: { cost: Estimate }) {
  const { weight_grams, requested_grams, cents } = cost.portion_costs
  return (
    <div className="stack">
      {cost.complete ? (
        <div>
          <strong>
            Batch · {weight_grams} g · {euro(cost.total_cents)}
          </strong>
          <p>
            {euro(cents.per_100g)} per 100 g{" "}
            {cents.serving != null && " · " + euro(cents.serving) + " per serving"}
          </p>
          {requested_grams != null && (
            <strong role="status">
              Your {requested_grams} g · {euro(cents.requested)}
            </strong>
          )}
        </div>
      ) : (
        <strong>Incomplete subtotal · {euro(cost.subtotal_cents)}</strong>
      )}
      {cost.missing_item_ids.map((id) => (
        <Missing key={id} id={id} />
      ))}
      {cost.ingredients.map((i) => (
        <div key={i.listing.id}>
          <strong>{i.listing.original_name}</strong>
          <p>
            {i.grams} g used · {euro(i.cost_cents)}
            {i.quote.promotion && " · Discount applied"}
          </p>
          <small>
            Buying {i.quote.packs} whole {i.quote.packs === 1 ? "pack" : "packs"} ·{" "}
            {euro(i.quote.total_cents)}
          </small>
        </div>
      ))}
    </div>
  )
}
type Costs = { ranked: Estimate[]; incomplete: Estimate[] }
function Comparison({ id, grams }: { id: number; grams?: number }) {
  const { id: user } = useAccount()
  const { includes, eligibility } = useMarket()
  if (grams) eligibility.set("grams", String(grams))
  const result = useRead<Costs>(
    user,
    recipesPath(user) + "/" + id + "/costs?" + eligibility,
    true,
    0,
    60000,
  )
  if (result.error) return <Failure error={result.error} retry={result.refetch} />
  if (!result.data) return <Loading />
  const ranked = result.data.ranked.filter((c) => includes(c.store))
  const partial = result.data.incomplete.filter((c) => includes(c.store))
  const best = ranked[0]?.total_cents
  const tied = ranked.filter((c) => c.total_cents === best).length > 1
  return (
    <>
      {!ranked.length && <p>No complete estimate for the selected stores.</p>}
      {[...ranked, ...partial].map((c) => (
        <details key={c.store.id} className="card">
          <summary>
            {label(c.store)} · {c.complete ? euro(c.total_cents) : "Incomplete"}{" "}
            {c.complete &&
              c.total_cents === best &&
              (tied ? "· Joint lowest" : "· Lowest complete")}
            {c.complete && grams && " · Portion " + euro(c.portion_costs.cents.requested)}
          </summary>
          <Breakdown cost={c} />
        </details>
      ))}
    </>
  )
}
function Cost({ id, grams }: { id: number; grams?: number }) {
  const { id: user } = useAccount()
  const { selected, eligibility, source, terms } = useMarket()
  const [multiple, compare] = useState(false)
  const [choice, choose] = useState("")
  const store = selected.find((s) => String(s.id) === choice) ?? selected[0]
  if (grams) eligibility.set("grams", String(grams))
  if (store) eligibility.set("store_id", String(store.id))
  const path = recipesPath(user) + "/" + id + "/cost?" + eligibility
  const result = useRead<Estimate>(user, path, !multiple && !!store, 0, 60000)
  return (
    <section className="stack">
      <MarketSettings />
      <div className="row spread wrap">
        <small>{terms}</small>
        <Button className="soft" aria-pressed={multiple} onClick={() => compare(!multiple)}>
          {multiple ? "One store" : "Compare stores"}
        </Button>
      </div>
      <p>
        Ingredient cost uses only the amount in the recipe. Finished weight sets the cost of each
        portion.
      </p>
      {source.error ? (
        <Failure error={source.error} retry={source.refetch} />
      ) : !source.data ? (
        <Loading />
      ) : !store ? (
        <p>Select a store for an estimate.</p>
      ) : multiple ? (
        <Comparison id={id} grams={grams} />
      ) : (
        <>
          <label className="field">
            Estimate at
            <select value={store.id} onChange={(e) => choose(e.target.value)}>
              {selected.map((s) => (
                <option key={s.id} value={s.id}>
                  {label(s)}
                </option>
              ))}
            </select>
          </label>
          {result.error ? (
            <Failure error={result.error} retry={result.refetch} />
          ) : !result.data ? (
            <Loading />
          ) : (
            <Breakdown cost={result.data} />
          )}
        </>
      )}
    </section>
  )
}
export function RecipeCost(props: { id: number; grams?: number }) {
  const [open, show] = useState(false)
  return (
    <>
      <Button className="soft" aria-expanded={open} onClick={() => show(!open)}>
        {open ? "Hide cost" : "Estimate cost"}
      </Button>
      {open && <Cost {...props} />}
    </>
  )
}
