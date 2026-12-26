import { Eye, Check } from "lucide-react"
import { useState } from "react"
import { useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { useMarket, label } from "../prices/market"
import { Button, Loading } from "../ui/controls"
import { open, tasks, type Operation, type Run } from "./catalog"

const hints = {
  import: "Find new foods and link verified matches. Existing store codes are skipped.",
  refresh_prices: "Record current offers without changing food details or removing past prices.",
  find_nutrition:
    "Compare other catalog foods and look up barcodes on Open Food Facts (ODbL). Similar names need review.",
  recover_nutrition:
    "Recheck linked shop labels. Only fill missing nutrients and flag conflicting labels for review.",
  refresh_products:
    "Update nutrition, images and missing package sizes. Manual edits are preserved.",
}
export function RunForm({ runs, refresh }: { runs: Run[]; refresh: () => void }) {
  const [operation, setOperation] = useState<Operation>("import")
  const [shop, select] = useState("all")
  const [confirm, ask] = useState(false)
  const { all, source } = useMarket()
  const stores = all.filter((s) => s.imports_available && !s.area)
  const selected = stores.find((s) => s.source === shop)
  const start = useWrite("catalog_runs", "POST", () => {
    ask(false)
    refresh()
  })
  const busy = runs.some((r) => open(r) && (shop === "all" || shop === r.source))
  const disabled = busy || start.isPending || !stores.length || (shop !== "all" && !selected)
  const submit = (dry_run: boolean) => start.mutate({ operation, source: shop, dry_run })

  if (source.error) return <Failure error={source.error} retry={source.refetch} />
  if (!source.data) return <Loading />
  return (
    <section className="card catalog-form stack" aria-label="Start a catalog run">
      <h2>Start a run</h2>
      <label className="field">
        Store
        <select
          value={shop}
          disabled={start.isPending}
          onChange={(e) => {
            select(e.target.value)
            ask(false)
            start.reset()
          }}
        >
          <option value="all">All available stores</option>
          {stores.map((s) => (
            <option key={s.id} value={s.source}>
              {label(s)}
            </option>
          ))}
        </select>
      </label>
      <label className="field">
        Task
        <select
          value={operation}
          disabled={start.isPending}
          onChange={(e) => {
            setOperation(e.target.value as Operation)
            ask(false)
            start.reset()
          }}
        >
          {Object.entries(tasks).map(([key, title]) => (
            <option key={key} value={key}>
              {title}
            </option>
          ))}
        </select>
      </label>
      <p className="catalog-note">{hints[operation]}</p>
      {!stores.length ? (
        <p>No stores are available.</p>
      ) : busy ? (
        <p role="status" className="catalog-warning">
          A selected store already has an open run. Pick another store or finish that run first.
        </p>
      ) : confirm ? (
        <div className="stack catalog-warning">
          <p>
            Apply <strong>{tasks[operation].toLowerCase()}</strong> to{" "}
            {selected ? label(selected) : "all available stores"}? Saved changes remain if you
            cancel later.
          </p>
          <div className="catalog-actions">
            <Button className="soft" disabled={start.isPending} onClick={() => ask(false)}>
              Back
            </Button>
            <Button disabled={disabled} onClick={() => submit(false)}>
              Confirm run
            </Button>
          </div>
        </div>
      ) : (
        <>
          <div className="catalog-actions">
            <Button icon={Eye} disabled={disabled} onClick={() => submit(true)}>
              Preview
            </Button>
            <Button icon={Check} className="soft" disabled={disabled} onClick={() => ask(true)}>
              Apply changes…
            </Button>
          </div>
          <small>Preview checks products without changing your catalog.</small>
        </>
      )}
      {start.isPending && <small role="status">Starting…</small>}
      <Failure error={start.error} retry={refresh} />
    </section>
  )
}
