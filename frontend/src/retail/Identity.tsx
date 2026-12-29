import { useState } from "react"
import { cache, useRead, useWrite } from "../api/client"
import { useAccount } from "../auth/session"
import { Failure } from "../api/Failure"
import { keys, names } from "../diary/model"
import { FoodPhoto } from "../foods/FoodPhoto"
import { SearchList } from "../foods/SearchList"
import { labelUnit, type Food } from "../foods/food"
import { Button, Dialog, Loading } from "../ui/controls"
import { Source } from "../prices/OfferDetails"
import { pack, type Pack } from "../prices/format"
import type { Row, Selection } from "./publication"
import "./identity.css"
function knownPack(product: Pack) {
  return product.package_count || product.package_volume_ml || product.package_weight_grams
    ? pack(product)
    : null
}
function Evidence({ row, food }: { row: Row; food: Food }) {
  const p = row.proposal!
  const comparableBarcode =
    p.barcode && food.barcode && p.barcode.padStart(14, "0") === food.barcode.padStart(14, "0")
  const values = [
    ["Name", p.name, food.name],
    ["Barcode", p.barcode, food.barcode],
    ["Pack", knownPack(p), knownPack(food)],
    ["Label basis", "100 " + labelUnit(p), "100 " + labelUnit(food)],
    ...keys.map((k) => [
      names[k],
      p[`${k}_per_100${labelUnit(p)}`],
      food[`${k}_per_100${labelUnit(food)}`],
    ]),
  ]
  const different = ([field, a, b]: (typeof values)[number]) =>
    a != null && b != null && a !== b && !(field === "Barcode" && comparableBarcode)
  const changed = values.filter(different)
  return (
    <>
      {changed.length > 0 && (
        <strong className="review-warning">
          Differences · {changed.map(([name]) => name).join(", ")}
        </strong>
      )}
      {(p.brand || p.variant) && (
        <small>Source brand / variant · {[p.brand, p.variant].filter(Boolean).join(" ")}</small>
      )}
      <table className="identity">
        <caption>
          Label values
          {labelUnit(food) === labelUnit(p) ? " per 100 " + labelUnit(p) : " · different units"}
        </caption>
        <thead>
          <tr>
            <th>Field</th>
            <th>Source</th>
            <th>Catalog</th>
          </tr>
        </thead>
        <tbody>
          {(p.image_url || food.image_url) && (
            <tr>
              <th scope="row">Photo</th>
              <td>
                <FoodPhoto source={p.image_url} size="picker" />
              </td>
              <td>
                <FoodPhoto source={food.image_url} size="picker" />
              </td>
            </tr>
          )}
          {[...changed, ...values.filter((value) => !different(value))].map(([field, a, b]) => (
            <tr key={field} className={different([field, a, b]) ? "difference" : ""}>
              <th>{field}</th>
              <td>{a ?? "Unknown"}</td>
              <td>
                {b ?? "Unknown"}
                {different([field, a, b]) && <small>Different</small>}
              </td>
            </tr>
          ))}
        </tbody>
      </table>
      <div className="row spread wrap">
        <Source url={p.source_url || row.url} />
        <a target="_blank" rel="noreferrer" href={"/foods/" + food.id}>
          Catalog food ↗
        </a>
      </div>
    </>
  )
}
export function Identity({
  row,
  close,
  done,
}: {
  row: Row
  close: () => void
  done: (s?: Selection) => void
}) {
  const { id: user } = useAccount()
  const candidates = row.evidence?.candidates ?? []
  const [item, select] = useState<number | undefined>(
    row.linked_item_id ?? row.evidence?.matched_id ?? candidates[0]?.id,
  )
  const [finding, search] = useState(false)
  const [action, choose] = useState("")
  const result = useRead<{ item: Food }>(user, "items/" + item, !!item)
  const live = row.state === "published"
  const save = useWrite<{ revision: number }>("listing_reviews", "POST", ({ revision }) => {
    void cache.invalidateQueries()
    done(
      live || action === "reject"
        ? undefined
        : {
            id: row.id,
            revision,
            ...(action === "link" ? { item_id: item } : {}),
            corrections: {},
          },
    )
  })
  const p = row.proposal!
  const known = result.data?.item
  const mismatch = !!(
    p.barcode &&
    known?.barcode &&
    p.barcode.padStart(14, "0") !== known.barcode.padStart(14, "0")
  )
  const stale = save.error?.field("revision")
  const busy = save.isPending
  function pick(id: number) {
    select(id)
    search(false)
    choose("")
  }
  return (
    <Dialog
      title="Check product match"
      close={() => {
        if (!busy) close()
      }}
    >
      <div className="stack">
        {finding ? (
          <>
            <Button className="plain" onClick={() => search(false)}>
              Back to match
            </Button>
            <SearchList active choose={pick} />
          </>
        ) : (
          <>
            {candidates.length > 1 && (
              <label className="field">
                Suggested food
                <select value={item} onChange={(e) => pick(+e.target.value)}>
                  {candidates.map((c) => (
                    <option key={c.id} value={c.id}>
                      {c.name}
                    </option>
                  ))}
                </select>
              </label>
            )}
            <Button disabled={busy} className="soft" onClick={() => search(true)}>
              Find another food
            </Button>
            {mismatch && (
              <p role="alert">Barcodes conflict. Check the source or keep these foods separate.</p>
            )}
            {!item ? (
              <p>{p.name} · No match suggested.</p>
            ) : result.error ? (
              <Failure error={result.error} retry={result.refetch} />
            ) : !known ? (
              <Loading />
            ) : (
              <Evidence row={row} food={known} />
            )}

            <label className="field">
              Decision
              <select disabled={busy} value={action} onChange={(e) => choose(e.target.value)}>
                <option value="">Choose a decision</option>
                <option disabled={!known || mismatch} value="link">
                  Link this food
                </option>
                <option value="separate">Keep separate</option>
                <option disabled={!known} value="reject">
                  Reject suggestion
                </option>
              </select>
            </label>
            {action && (
              <small>
                {live
                  ? "This changes live comparisons immediately. "
                  : "Your decision is saved now. Publishing still requires confirmation. "}
                {action === "link"
                  ? "This store price will count toward the chosen food."
                  : action === "reject"
                    ? "Exclude this candidate from further matching. An existing match to this candidate will be removed."
                    : live
                      ? "Remove the current link from price comparisons."
                      : "Publish as a separate catalog food."}
              </small>
            )}
            {stale ? (
              <>
                <p role="alert">Another review changed this product.</p>
                <Button
                  onClick={() => {
                    void cache.invalidateQueries()
                    done()
                  }}
                >
                  Reload decision
                </Button>
              </>
            ) : (
              <>
                <Failure error={save.error} />
                <Button
                  disabled={!action || busy || (action === "link" && mismatch)}
                  onClick={() =>
                    save.mutate({
                      row_id: row.id,
                      revision: row.revision,
                      decision: action,
                      ...(action === "separate" ? {} : { item_id: item }),
                    })
                  }
                >
                  {live ? "Apply correction" : "Save decision"}
                </Button>
              </>
            )}
          </>
        )}
      </div>
    </Dialog>
  )
}
