import { WatchButton } from "./WatchForm"
import { useState } from "react"
import { useRead, type Page } from "../api/client"
import { useAccount } from "../auth/session"
import { Failure } from "../api/Failure"
import { Button, Field, Loading } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { positive } from "../foods/food"
import { GroupPicker, type Group } from "./GroupPicker"
import { useMarket } from "./market"
import { Ranked } from "./Ranked"
import type { Offer } from "./format"

const empty = { rank: "", brand: "", minimum_protein: "", maximum_price: "", discounts_only: false }
function Comparison({ group, packs }: { group: Group; packs: string }) {
  const { eligibility, choice } = useMarket()
  const [draft, set] = useState(empty)
  const [filters, apply] = useState(empty)
  const [page, select] = useState(1)
  const { brand, minimum_protein, maximum_price, discounts_only } = filters
  const { channel, stores, area } = choice
  const query = new URLSearchParams(eligibility)
  const params = {
    rank: filters.rank,
    brand: brand.trim(),
    minimum_protein: minimum_protein.replace(",", "."),
    maximum_price: maximum_price.replace(",", "."),
    discounts_only: discounts_only ? "true" : "",
    area,
    channel,
    store_ids: stores.join(","),
    packs,
    page: String(page),
  }
  for (const [key, value] of Object.entries(params)) if (value) query.set(key, value)
  const path = "alternative_groups/" + group.id + "/offers?" + query
  const result = useRead<{ offers: Offer[]; pagination: Page }>(
    useAccount().id,
    path,
    true,
    0,
    60000,
  )
  const invalid = (v: string) =>
    v && !positive(v) ? "Use a positive number with up to two decimals." : undefined
  const error = invalid(draft.minimum_protein) || invalid(draft.maximum_price)
  function update(value: typeof empty) {
    set(value)
    select(1)
    apply(value)
  }
  return (
    <>
      <form
        className="card stack"
        onSubmit={(e) => {
          e.preventDefault()
          if (!error) update(draft)
        }}
      >
        <div className="market-grid">
          {group.unit === "kg" && (
            <label className="field">
              Order by
              <select value={draft.rank} onChange={(e) => set({ ...draft, rank: e.target.value })}>
                <option value="">Price per kg</option>
                <option value="protein_cost">Cost per 100 g protein</option>
              </select>
            </label>
          )}
          <Field
            label="Brand"
            value={draft.brand}
            onChange={(e) => set({ ...draft, brand: e.target.value })}
            maxLength={255}
          />
          <Field
            label={"Maximum € / " + group.unit}
            inputMode="decimal"
            value={draft.maximum_price}
            error={invalid(draft.maximum_price)}
            onChange={(e) => set({ ...draft, maximum_price: e.target.value })}
          />
          <Field
            label="Minimum protein (g / 100 g)"
            inputMode="decimal"
            value={draft.minimum_protein}
            error={invalid(draft.minimum_protein)}
            onChange={(e) => set({ ...draft, minimum_protein: e.target.value })}
          />
        </div>
        <div className="row wrap spread">
          <label className="row">
            <input
              className="use-label"
              type="checkbox"
              checked={draft.discounts_only}
              onChange={(e) => set({ ...draft, discounts_only: e.target.checked })}
            />
            Discounts only
          </label>
          <div className="row wrap">
            <Button className="plain" onClick={() => update(empty)}>
              Clear filters
            </Button>
            <Button disabled={!!error} type="submit">
              Apply filters
            </Button>
          </div>
        </div>
      </form>
      {result.error ? (
        <Failure error={result.error} retry={result.refetch} />
      ) : !result.data ? (
        <Loading />
      ) : (
        <>
          <p role="status">
            {result.data.offers.length
              ? filters.rank
                ? "Sorted by cost per 100 g protein."
                : "Sorted by price per " + group.unit + "."
              : "No matching packs. Try fewer filters or another store."}{" "}
            Only packs with a known{" "}
            {group.unit === "kg" ? "weight" : group.unit === "litre" ? "volume" : "count"} can be
            compared.
          </p>
          {filters.rank && (
            <p>
              Price per kg × 10 ÷ grams of protein per 100 g. Foods with unknown or zero protein
              cannot be ranked.
            </p>
          )}
          <Ranked offers={result.data.offers} alternatives />
          <Pager page={result.data.pagination} select={select} />
        </>
      )}
    </>
  )
}
export function Alternatives({ id, packs }: { id: number; packs: string }) {
  const [group, select] = useState<Group>()
  return (
    <>
      {group && (
        <div>
          <WatchButton target={group} />
        </div>
      )}
      <GroupPicker current={group} choose={select} itemId={id} />
      {group && <Comparison key={group.id} group={group} packs={packs} />}
    </>
  )
}
