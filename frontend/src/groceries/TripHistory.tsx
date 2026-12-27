import { useState } from "react"
import { ChevronDown, History } from "lucide-react"
import { useRead, type Page } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Loading } from "../ui/controls"
import { Pager } from "../ui/Pager"

type Trip = { id: number; buyer: string | null; item_count: number; completed_at: string }
type Purchase = { id: number; name: string; quantity: string | null; unit: string | null }
type Trips = { trips: Trip[]; pagination: Page }
type Purchases = { items: Purchase[]; pagination: Page }

function dateLabel(date: Date) {
  const two = (n: number) => String(n).padStart(2, "0")
  return [date.getFullYear(), two(date.getMonth() + 1), two(date.getDate())].join("/")
}

function quantity(item: Purchase) {
  if (!item.unit || !item.quantity) return ""
  const value = Number(item.quantity)
  const unit = item.unit === "grams" ? "g" : value === 1 ? item.unit.replace(/s$/, "") : item.unit
  return " · " + value + " " + unit
}

function PurchasedItems({ path }: { path: string }) {
  const { id } = useAccount()
  const [page, select] = useState(1)
  const items = useRead<Purchases>(id, path + "?per_page=50&page=" + page)
  if (items.error) return <Failure error={items.error} retry={items.refetch} />
  if (!items.data) return <Loading />
  return (
    <>
      <ul>
        {items.data.items.map((line) => (
          <li key={line.id}>
            {line.name}
            {quantity(line)}
          </li>
        ))}
      </ul>
      <Pager page={items.data.pagination} select={select} />
    </>
  )
}

function TripRow({ trip, path }: { trip: Trip; path: string }) {
  const [open, toggle] = useState(false)
  const date = new Date(trip.completed_at)
  return (
    <details className="trip-row" onToggle={(event) => toggle(event.currentTarget.open)}>
      <summary>
        <div>
          <time dateTime={trip.completed_at}>
            {dateLabel(date)} ·{" "}
            {date.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })}
          </time>
          <strong>
            {trip.buyer ?? "Former member"} bought {trip.item_count}{" "}
            {trip.item_count === 1 ? "item" : "items"}
          </strong>
        </div>
        <ChevronDown size={20} aria-hidden="true" />
      </summary>
      {open && <PurchasedItems path={path + "/" + trip.id} />}
    </details>
  )
}

export function TripHistory({ listPath, revision }: { listPath: string; revision?: string }) {
  const { id } = useAccount()
  const [page, select] = useState(1)
  const path = listPath + "/trips"
  const history = useRead<Trips>(id, path + "?per_page=10&page=" + page, true, 0, false, revision)
  if (history.error) return <Failure error={history.error} retry={history.refetch} />
  if (!history.data?.trips.length && page === 1) return null
  return (
    <section className="card">
      <h2 className="row">
        <History size={22} aria-hidden="true" />
        Purchase history
      </h2>
      {history.data?.trips.map((trip) => (
        <TripRow key={trip.id} path={path} trip={trip} />
      ))}
      {history.data && <Pager page={history.data.pagination} select={select} />}
    </section>
  )
}
