import { Eye } from "lucide-react"
import { useState } from "react"
import { useRead, useWrite, type Page } from "../api/client"
import { useAccount } from "../auth/session"
import { Failure } from "../api/Failure"
import { Loading, Button } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { euro } from "./format"
import { label, useMarket } from "./market"
import { WatchButton, refreshWatches, type Watch } from "./WatchForm"
function Row({ watch: w, removed }: { watch: Watch; removed: () => void }) {
  const { all } = useMarket()
  const store = all.find((s) => s.id === w.store_id)
  const [confirm, ask] = useState(false)
  const path = "price_watches/" + w.id
  const pause = useWrite(path, "PATCH", refreshWatches)
  const remove = useWrite(path, "DELETE", removed)
  return (
    <article className="card stack">
      <h3>
        {w.target.name}
        {w.paused && " · Paused"}
      </h3>
      <p>
        {w.target_cents ? "At most " + euro(w.target_cents) + " / " + w.unit : "New discount"} ·{" "}
        {store ? label(store) : w.store_id ? "Unavailable store" : w.area || "All stores"}
      </p>
      <small>{[w.cards, w.coupons].filter(Boolean).join(", ") || "No card or coupon"}</small>
      <div className="row wrap">
        {confirm ? (
          <>
            <Button onClick={() => remove.mutate(undefined)} disabled={remove.isPending}>
              Confirm deletion
            </Button>
            <Button className="plain" onClick={() => ask(false)}>
              Cancel
            </Button>
          </>
        ) : (
          <>
            <Button
              className="soft"
              disabled={pause.isPending}
              onClick={() => pause.mutate({ paused: !w.paused })}
            >
              {w.paused ? "Resume" : "Pause"}
            </Button>
            <WatchButton target={w.target} watch={w} />
            <Button className="plain" onClick={() => ask(true)}>
              Delete watch
            </Button>
          </>
        )}
      </div>
      <Failure error={pause.error ?? remove.error} />
    </article>
  )
}
export function Watches() {
  const [page, select] = useState(1)
  const [open, show] = useState(false)
  const result = useRead<{ watches: Watch[]; pagination: Page }>(
    useAccount().id,
    "price_watches?page=" + page,
    open,
    0,
  )
  return (
    <details onToggle={(e) => show(e.currentTarget.open)} className="card">
      <summary>
        <Eye aria-hidden="true" size={18} />
        My price watches
      </summary>
      {open &&
        (result.error ? (
          <Failure error={result.error} retry={result.refetch} />
        ) : !result.data ? (
          <Loading />
        ) : (
          <div className="stack">
            {!result.data.watches.length && (
              <p>No watches yet. Open a food, then Prices to set an alert.</p>
            )}
            {result.data.watches.map((w) => (
              <Row
                key={w.id}
                watch={w}
                removed={() => {
                  if (result.data.watches.length === 1 && page > 1) select(page - 1)
                  refreshWatches()
                }}
              />
            ))}
            <Pager page={result.data.pagination} select={select} />
          </div>
        ))}
    </details>
  )
}
