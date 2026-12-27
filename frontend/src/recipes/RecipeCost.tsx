import { fractionLabel } from "../diary/portionLabel"
import { Calculator, Store as StoreIcon } from "lucide-react"
import { useState } from "react"
import { useQuery } from "@tanstack/react-query"
import { api, type ApiError } from "../api/client"
import { useDebounce } from "../foods/Preview"
import type { BatchAmounts } from "../diary/recipePortion"
import "./recipeCost.css"
import { useAccount } from "../auth/session"
import { Failure } from "../api/Failure"
import { Button, Loading, Problem } from "../ui/controls"
import { MarketSettings } from "../prices/Preferences"
import { label, useMarket, type Store } from "../prices/market"
import { euro, type Offer } from "../prices/format"
import { recipesPath } from "./model"

type Props = {
  id: number
  grams?: number
  fraction?: number
  amounts?: BatchAmounts & { food_log_entry_id?: number }
  invalid?: boolean
}
type Estimate = {
  store: Store
  total_cents: number | null
  subtotal_cents: number
  complete: boolean
  missing_names: Record<number, string>
  missing_item_ids: number[]
  ingredients: (Offer & { millilitres?: number; grams?: number; cost_cents: number })[]
  portion_costs: {
    weight_grams: number | null
    requested_fraction?: number
    requested_grams: number | null
    cents: { per_100g: number | null; serving: number | null; requested: number | null }
  }
}
function Breakdown({ cost }: { cost: Estimate }) {
  const { weight_grams, requested_grams, requested_fraction, cents } = cost.portion_costs
  return (
    <div className="stack">
      {cost.complete ? (
        <div className="recipe-price-summary">
          <strong
            role={
              requested_grams != null && requested_grams === weight_grams ? "status" : undefined
            }
          >
            Batch {weight_grams != null && <>· {weight_grams} g </>}· {euro(cost.total_cents)}
          </strong>
          {cents.per_100g != null && (
            <p>
              {euro(cents.per_100g)} per 100 g{" "}
              {cents.serving != null && " · " + euro(cents.serving) + " per serving"}
            </p>
          )}
          {requested_fraction != null && (
            <strong role="status">
              {fractionLabel(requested_fraction)} · {euro(cents.requested)}
            </strong>
          )}
          {requested_grams != null && requested_grams !== weight_grams && (
            <strong role="status">
              Your {requested_grams} g · {euro(cents.requested)}
            </strong>
          )}
        </div>
      ) : (
        <strong>Incomplete subtotal · {euro(cost.subtotal_cents)}</strong>
      )}
      {cost.missing_item_ids.map((id) => (
        <small key={id}>{cost.missing_names[id]} · Price or package weight unavailable</small>
      ))}
      {cost.ingredients.map((i) => (
        <div key={i.listing.id}>
          <strong>{i.listing.original_name}</strong>
          <p>
            {i.millilitres != null ? i.millilitres + " ml" : i.grams + " g"} used ·{" "}
            {euro(i.cost_cents)}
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
function Comparison({ costs, grams }: { costs: Costs; grams?: number }) {
  const { includes } = useMarket()
  const ranked = costs.ranked.filter((c) => includes(c.store))
  const partial = costs.incomplete.filter((c) => includes(c.store))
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
            {c.complete &&
              (c.portion_costs.requested_fraction ||
                (grams && grams !== c.portion_costs.weight_grams)) &&
              " · Portion " + euro(c.portion_costs.cents.requested)}
          </summary>
          <Breakdown cost={c} />
        </details>
      ))}
    </>
  )
}
function EstimateResult({
  user,
  path,
  amounts,
  grams,
  invalid,
}: Pick<Props, "amounts" | "grams" | "invalid"> & { user: number; path: string }) {
  // Price previews are read-only, including POST requests with a batch in the body.
  const key = JSON.stringify([path, amounts])
  const ready = useDebounce(key) === key && !invalid
  const result = useQuery<Estimate | Costs, ApiError>({
    queryKey: [user, path, amounts],
    enabled: ready,
    staleTime: 0,
    refetchInterval: 60000,
    queryFn: ({ signal }) =>
      api<Estimate | Costs>(path, amounts ? { method: "POST", body: amounts, signal } : { signal }),
  })
  if (invalid) return <p>Enter valid weights to see the estimate.</p>
  if (!ready) return <Loading>Updating estimate…</Loading>
  if (result.error?.status === 409)
    return <Problem>The ingredients changed. Reload this page before estimating the cost.</Problem>
  if (result.error) return <Problem retry={result.refetch}>Couldn’t load current prices.</Problem>
  if (!result.data) return <Loading />
  return "ranked" in result.data ? (
    <Comparison costs={result.data} grams={grams} />
  ) : (
    <Breakdown cost={result.data} />
  )
}
function Cost({ id, grams, fraction, amounts, invalid }: Props) {
  const { id: user } = useAccount()
  const { selected, eligibility, source, terms } = useMarket()
  const [multiple, compare] = useState(false)
  const [choice, choose] = useState("")
  const store = selected.find((s) => String(s.id) === choice) ?? selected[0]
  if (fraction) eligibility.set("batch_fraction", String(fraction))
  if (grams) eligibility.set("grams", String(grams))
  if (store && !multiple) eligibility.set("store_id", String(store.id))
  const path = recipesPath(user) + "/" + id + (multiple ? "/costs?" : "/cost?") + eligibility
  return (
    <section className="stack">
      <MarketSettings />
      <div className="row spread wrap">
        <small>{terms}</small>
        <Button
          icon={StoreIcon}
          className="soft"
          aria-pressed={multiple}
          onClick={() => compare(!multiple)}
        >
          {multiple ? "One store" : "Compare stores"}
        </Button>
      </div>
      <p className="small">
        {amounts
          ? "Uses current prices and skips ingredients set to 0 g."
          : "Ingredient cost uses only the amount in the recipe. Finished weight sets the cost of each portion."}
      </p>
      {source.error ? (
        <Failure error={source.error} retry={source.refetch} />
      ) : !source.data ? (
        <Loading />
      ) : !store ? (
        <p>Select a store for an estimate.</p>
      ) : (
        <>
          {!multiple && (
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
          )}
          <EstimateResult
            user={user}
            path={path}
            grams={grams}
            amounts={amounts}
            invalid={invalid}
          />
        </>
      )}
    </section>
  )
}
export function RecipeCost(props: Props) {
  const [open, show] = useState(false)
  const invalidClosed = props.invalid && !open
  return (
    <>
      <Button
        icon={Calculator}
        className="soft"
        aria-expanded={open}
        disabled={invalidClosed}
        onClick={() => show(!open)}
      >
        {open ? "Hide cost" : "Estimate cost"}
      </Button>
      {open && <Cost {...props} />}
    </>
  )
}
