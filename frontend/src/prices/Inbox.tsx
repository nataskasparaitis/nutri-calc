import { useState } from "react"
import { Link } from "react-router-dom"
import { useAccount } from "../auth/session"
import { useRead, useWrite, type Page } from "../api/client"
import { Failure } from "../api/Failure"
import { Button, Loading } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { Source } from "./OfferDetails"
import { label } from "./market"
import { refreshWatches } from "./WatchForm"
import { conditions, euro, when, type Offer } from "./format"

type Message = { id: number; read_at: string | null; offer: Offer & { name: string } }
function Match({ message }: { message: Message }) {
  const { listing, quote: q, name, store } = message.offer
  const read = useWrite("price_notifications/" + message.id, "PATCH", refreshWatches)
  const expired = !!q.valid_until && Date.parse(q.valid_until) <= Date.now()
  const old = Date.parse(q.checked_at) <= Date.now() - 48 * 3600000
  const verify = useRead<{ quote: { total_cents: number } | null }>(
    useAccount().id,
    "store_items/" + listing.id + "/quote?packs=" + q.packs,
    !expired && !old,
  )
  const state = expired
    ? "Expired"
    : old
      ? "Last checked over 48 hours ago"
      : verify.error?.status === 404
        ? "Unavailable"
        : verify.data?.quote === null
          ? "Check eligibility and availability"
          : verify.data?.quote?.total_cents === q.total_cents
            ? "Current price"
            : "Check current terms"
  return (
    <article className="card stack">
      <h3>{name}</h3>
      <span>{label(store)}</span>
      <strong>
        {euro(q.total_cents)} for {q.packs} {q.packs === 1 ? "pack" : "packs"} · {state}
      </strong>
      {conditions(q.conditions) && <span>{conditions(q.conditions)}</span>}
      <small>
        Checked {when(q.checked_at)}
        {q.valid_until && " · Ends " + when(q.valid_until)}
      </small>
      <div className="row wrap spread">
        <Link to={"/prices/" + listing.item_id}>Compare now</Link>
        <Source url={listing.source_url} />
      </div>
      {!message.read_at ? (
        <Button className="soft" disabled={read.isPending} onClick={() => read.mutate({})}>
          Mark as read
        </Button>
      ) : (
        <small>Read</small>
      )}
      <Failure error={read.error} />
    </article>
  )
}
export function Inbox() {
  const [page, select] = useState(1)
  const result = useRead<{ notifications: Message[]; pagination: Page }>(
    useAccount().id,
    "price_notifications?page=" + page,
    true,
    0,
    60000,
  )
  const unread = result.data?.notifications.filter((m) => !m.read_at).length
  const [open, show] = useState(false)
  return (
    <details onToggle={(e) => show(e.currentTarget.open)} className="card">
      <summary>
        Price alerts{" "}
        <span aria-live="polite">{unread ? "· " + unread + " unread on this page" : ""}</span>
      </summary>
      {open &&
        (result.error ? (
          <Failure error={result.error} retry={result.refetch} />
        ) : !result.data ? (
          <Loading />
        ) : (
          <div className="stack">
            {!result.data.notifications.length && (
              <p>No alerts yet. Your price watches will appear here when an offer matches.</p>
            )}
            {result.data.notifications.map((m) => (
              <Match key={m.id} message={m} />
            ))}
            <Pager page={result.data.pagination} select={select} />
          </div>
        ))}
    </details>
  )
}
