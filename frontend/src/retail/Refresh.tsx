import "./identity.css"
import { ArrowLeft } from "lucide-react"
import { useEffect, useRef, useState } from "react"
import { Link } from "react-router-dom"
import { cache, useRead, type Page } from "../api/client"
import { useAccount } from "../auth/session"
import { Failure } from "../api/Failure"
import { Button, Loading } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { useMarket, label, toggle, type Store } from "../prices/market"
import { when, euro, conditions } from "../prices/format"
import { Source } from "../prices/OfferDetails"
import { recheck, type Observation, type Outcome } from "./recheck"

type Status = {
  refresh: {
    last_attempt_at: string | null
    last_success_at: string | null
    last_failure_at: string | null
    next_check_at: string | null
  }
  capacity: { listings: number; interval_minutes: number; over_capacity: boolean }
  listings: Observation[]
  pagination: Page
  stale_after_hours: number
}
const stamp = (date: string | null) => (date ? when(date) : "None recorded")
function stalePrice(row: Observation, hours: number) {
  return !row.price || Date.parse(row.price.checked_at) < Date.now() - hours * 3600000
}
function LastCheck({ row, hours }: { row: Observation; hours: number }) {
  const p = row.price
  if (!p) return <p>No recorded price.</p>
  const stale = stalePrice(row, hours)
  const ended = p.valid_until && Date.parse(p.valid_until) <= Date.now()
  const previous = row.failure || stale || !p.available
  const offer = p.discount_price_cents ?? p.advertised_price_cents
  return (
    <>
      <p>
        {previous ? "Reference only · " : ""}Regular {euro(p.price_cents)}{" "}
        {offer != null && " · " + (ended ? "Ended offer " : "Offer ") + euro(offer)}
      </p>
      <small>
        {conditions(p)} {p.valid_from && "From " + when(p.valid_from)}{" "}
        {p.valid_until && "Until " + when(p.valid_until)}
      </small>
      <p>
        {stale ? "Stale · " : ""}
        {!p.available && "Unavailable · "}Checked {when(p.checked_at)}
      </p>
    </>
  )
}
function Dashboard({ store }: { store: Store }) {
  const { id } = useAccount()
  const [page, select] = useState(1)
  const [filter, show] = useState("all")
  const [selected, choose] = useState<number[]>([])
  const [outcomes, report] = useState<Record<number, Outcome>>({})
  const [busy, lock] = useState(false)
  const active = useRef<AbortController | null>(null)
  useEffect(() => () => active.current?.abort(), [])
  const path = "stores/" + store.id + "/refresh_status?page=" + page
  const result = useRead<Status>(id, path, true, 0, busy ? false : 60000)
  async function run(rows: Observation[]) {
    if (active.current) return
    const controller = new AbortController()
    active.current = controller
    lock(true)
    report({})
    for (const row of rows) {
      const outcome = await recheck(row, controller.signal)
      if (controller.signal.aborted) return
      report((old) => ({ ...old, [row.id]: outcome }))
    }
    active.current = null
    choose([])
    lock(false)
    void cache.invalidateQueries({
      predicate: (q) =>
        q.queryKey[0] === id &&
        /refresh_status|store_items|offers|cost|basket|notifications/.test(String(q.queryKey[1])),
    })
  }
  if (result.error) return <Failure error={result.error} retry={result.refetch} />
  if (!result.data) return <Loading />
  const { refresh: r, listings, pagination, capacity, stale_after_hours } = result.data
  const states = Object.values(outcomes)
  const failed = (row: Observation) => outcomes[row.id] === "Failed" || !!row.failure
  const failures = listings.filter(failed)
  const stale = listings.filter((row) => stalePrice(row, stale_after_hours))
  const visible =
    filter === "failed"
      ? failures
      : filter === "stale"
        ? stale
        : [...failures, ...listings.filter((row) => !failed(row))]
  const chosen = listings.filter((row) => selected.includes(row.id))
  const retry = listings.filter((row) => outcomes[row.id] === "Failed")
  return (
    <>
      <div className="card stack">
        <h2>{label(store)}</h2>
        <p>
          {capacity.listings} listings · Every {capacity.interval_minutes} minutes
        </p>
        <details>
          <summary>Check schedule and history</summary>
          <small>
            Last attempt · {stamp(r.last_attempt_at)}
            <br />
            Last success · {stamp(r.last_success_at)}
            <br />
            Last failure · {stamp(r.last_failure_at)}
            <br />
            Next check · {stamp(r.next_check_at)}
          </small>
        </details>
        {capacity.over_capacity && (
          <p role="alert">Some listings may go stale before the next pass.</p>
        )}
        <label className="field">
          Show on this page
          <select value={filter} onChange={(event) => show(event.target.value)}>
            <option value="all">All listings ({listings.length})</option>
            <option value="failed">Failed checks ({failures.length})</option>
            <option value="stale">Stale or missing prices ({stale.length})</option>
          </select>
        </label>
        <small>
          {chosen.length} selected on this page ·{" "}
          {visible.filter((row) => selected.includes(row.id)).length} shown. Changing pages clears
          selection.
        </small>
        <Button
          disabled={busy || !chosen.length || !store.imports_available}
          onClick={() => void run(chosen)}
        >
          {busy ? "Checking…" : "Recheck selected (" + chosen.length + ")"}
        </Button>
        {!busy && !!retry.length && !chosen.length && store.imports_available && (
          <Button className="soft" onClick={() => void run(retry)}>
            Retry failed checks ({retry.length})
          </Button>
        )}
        {!store.imports_available && <small>Manual checks unavailable for this source.</small>}
        {!!states.length && (
          <p role="status">
            {["Changed", "Unchanged", "Failed"]
              .map((s) => s + " " + states.filter((v) => v === s).length)
              .join(" · ")}
          </p>
        )}
      </div>
      {visible.length === 0 && <p>No listings match on this page.</p>}
      {visible.map((row) => (
        <article key={row.id} className="card stack">
          <label className="row">
            <input
              type="checkbox"
              className="use-label"
              checked={selected.includes(row.id)}
              disabled={busy || !store.imports_available}
              onChange={() => choose(toggle(selected, row.id))}
            />
            {row.original_name}
          </label>
          {row.failure ? (
            <strong className="review-warning">
              Last check failed · {row.failure} · {stamp(row.failed_at)}
            </strong>
          ) : (
            outcomes[row.id] === "Failed" && (
              <strong className="review-warning">Manual check failed</strong>
            )
          )}
          {failed(row) || stalePrice(row, stale_after_hours) || !row.price?.available ? (
            <LastCheck row={row} hours={stale_after_hours} />
          ) : (
            <details>
              <summary>Price and conditions · {stamp(row.price.checked_at)}</summary>
              <LastCheck row={row} hours={stale_after_hours} />
            </details>
          )}
          <div className="row spread wrap">
            <Source url={row.source_url} />
            <strong>{outcomes[row.id]}</strong>
          </div>
        </article>
      ))}
      {!busy && (
        <Pager
          page={pagination}
          select={(n) => {
            choose([])
            report({})
            select(n)
          }}
        />
      )}
    </>
  )
}
export function Refresh() {
  const { all, source } = useMarket()
  const [current, select] = useState("")
  const store = all.find((s) => String(s.id) === current)
  return (
    <div className="narrow stack">
      <Link className="icon-link" to="/prices">
        <ArrowLeft aria-hidden="true" size={18} />
        Stores &amp; offers
      </Link>
      <h1>Price checks</h1>
      {source.error ? (
        <Failure error={source.error} retry={source.refetch} />
      ) : !source.data ? (
        <Loading />
      ) : (
        <label className="field">
          Store and area
          <select value={current} onChange={(e) => select(e.target.value)}>
            <option value="">Choose a source</option>
            {all.map((s) => (
              <option key={s.id} value={s.id}>
                {label(s)}
              </option>
            ))}
          </select>
        </label>
      )}
      {store && <Dashboard key={store.id} store={store} />}
    </div>
  )
}
