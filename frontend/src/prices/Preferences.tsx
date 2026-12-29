import { useState } from "react"
import { SearchList } from "../foods/SearchList"
import { RotateCcw, LayoutDashboard, ListChecks, Import, ArrowLeft, Store } from "lucide-react"
import { useAccount } from "../auth/session"
import { useMutation } from "@tanstack/react-query"
import { api } from "../api/client"
import { Inbox } from "./Inbox"
import { Watches } from "./Watches"
import { ManageGroups } from "./ManageGroups"
import { useStoreNavigation } from "./storeNavigation"
import { Link, useNavigate } from "react-router-dom"
import { Button, Field, Loading, Dialog } from "../ui/controls"
import { Failure } from "../api/Failure"
import { defaults, label, programs, toggle, useMarket, type StoredChoices } from "./market"
import "./prices.css"

function SaveChoices({ available }: { available: boolean }) {
  const { choice, saved, remember } = useMarket()
  const path = "users/" + useAccount().id + "/store_preferences"
  const { area, channel, stores, cards } = choice
  const same =
    saved &&
    saved.area === area &&
    saved.channel === channel &&
    stores.length === saved.stores.length &&
    stores.every((id) => saved.stores.includes(id)) &&
    cards.length === saved.cards.length &&
    cards.every((card) => saved.cards.includes(card))
  const write = useMutation({
    mutationFn: (next: StoredChoices | undefined) =>
      next ? api<void>(path, { method: "PUT", body: next }) : api<void>(path, { method: "DELETE" }),
    onSuccess: (_, next) => remember(next),
  })
  return (
    <div className="stack">
      <small aria-live="polite">
        {same ? "Choices saved to your account." : "Unsaved choices reset on reload."} Coupon labels
        stay temporary.
      </small>
      <div className="row wrap">
        <Button
          disabled={!available || same || write.isPending}
          onClick={() => write.mutate({ area, channel, stores, cards })}
        >
          Save choices
        </Button>
        {saved && (
          <Button
            className="soft"
            disabled={write.isPending}
            onClick={() => write.mutate(undefined)}
          >
            Forget saved choices
          </Button>
        )}
      </div>
      {write.error && (
        <p role="alert">Couldn’t update your saved choices. Check the stores and try again.</p>
      )}
    </div>
  )
}
export function Preferences() {
  const { all, available, source, choice, change, selected } = useMarket()
  if (source.error) return <Failure error={source.error} retry={source.refetch} />
  if (!source.data) return <Loading />
  if (!all.length)
    return (
      <>
        <p>No stores are available yet.</p>
        <SaveChoices available={false} />
      </>
    )
  const unavailable = choice.stores.length > selected.length
  return (
    <div className="stack">
      <div className="market-grid">
        <label className="field">
          Area
          <select
            value={choice.area}
            onChange={(e) => change({ ...choice, area: e.target.value, stores: [] })}
          >
            <option value="">All areas</option>
            {[...new Set(all.map((s) => s.area))].filter(Boolean).map((a) => (
              <option key={a}>{a}</option>
            ))}
          </select>
        </label>
        <label className="field">
          Shopping method
          <select
            value={choice.channel}
            onChange={(e) => change({ ...choice, channel: e.target.value, stores: [] })}
          >
            <option value="">Online &amp; in store</option>
            <option value="online">Online</option>
            <option value="in_store">In store</option>
          </select>
        </label>
      </div>
      <fieldset className="market-options">
        <legend>Stores</legend>
        <div className="row wrap">
          <Button
            className={choice.stores.length ? "plain" : "soft"}
            aria-pressed={!choice.stores.length}
            onClick={() => change({ ...choice, stores: [] })}
          >
            All matching stores ({available.length})
          </Button>
          {choice.stores.length > 0 && <strong>Custom selection</strong>}
        </div>
        <small>
          Check stores below to narrow the results. Deals only means other prices are unknown.
        </small>
        {available.map((s) => (
          <label className="row" key={s.id}>
            <input
              className="use-label"
              type="checkbox"
              checked={choice.stores.includes(s.id)}
              onChange={() => change({ ...choice, stores: toggle(choice.stores, s.id) })}
            />
            <span>
              {label(s)}
              {s.coverage === "promotions" && <strong> · Deals only</strong>}
            </span>
          </label>
        ))}
        {unavailable && (
          <p role="alert">
            Some selected stores are unavailable. Reset choices to select new stores.
          </p>
        )}
        {!available.length && <p>No match. Try another area or method.</p>}
      </fieldset>
      <fieldset className="market-options">
        <legend>Loyalty cards</legend>
        <div className="row wrap">
          {Object.entries(programs).map(([id, name]) => (
            <label key={id}>
              <input
                className="use-label"
                type="checkbox"
                checked={choice.cards.includes(id)}
                onChange={() => change({ ...choice, cards: toggle(choice.cards, id) })}
              />
              {name}
            </label>
          ))}
        </div>
        <Field
          label="Coupon labels"
          hint="Use the names shown on offers, separated by commas. Never enter card numbers or passwords."
          autoComplete="off"
          maxLength={100}
          value={choice.coupons}
          onChange={(e) => change({ ...choice, coupons: e.target.value })}
        />
      </fieldset>
      <div className="row wrap spread">
        <span role="status">
          {selected.length} {selected.length === 1 ? "store" : "stores"} included
        </span>
        <Button icon={RotateCcw} className="soft" onClick={() => change(defaults)}>
          Reset choices
        </Button>
      </div>
      <SaveChoices available={!unavailable && selected.length > 0} />
    </div>
  )
}
export function MarketSettings() {
  const { terms, selected, choice } = useMarket()
  return (
    <details className="card">
      <summary>
        <Store aria-hidden="true" size={18} />
        Stores &amp; offers ·{" "}
        {choice.stores.length
          ? selected.length + " selected"
          : "All " + selected.length + " matching"}
      </summary>
      <p>
        {choice.area || "All areas"} · {terms}
      </p>
      <Preferences />
    </details>
  )
}
function FindPrices() {
  const [open, show] = useState(false)
  const navigate = useNavigate()
  const { compare } = useStoreNavigation()
  return (
    <>
      <Button icon={Store} onClick={() => show(true)}>
        Find a food to compare
      </Button>
      {open && (
        <Dialog title="Find a food to compare" close={() => show(false)}>
          <SearchList
            active
            choose={(id) => {
              const { to, state } = compare(id)
              void navigate(to, { state })
            }}
          />
        </Dialog>
      )}
    </>
  )
}
export function Prices() {
  const { foods } = useStoreNavigation()
  return (
    <div className="narrow stack">
      <Link className="icon-link" to={foods}>
        <ArrowLeft aria-hidden="true" size={18} />
        Back to foods
      </Link>
      <h1>Stores &amp; offers</h1>
      <FindPrices />
      <Inbox />
      <Watches />
      <div className="market-grid">
        {useAccount().admin && (
          <>
            <Link className="btn soft" to="/catalog">
              <LayoutDashboard aria-hidden="true" size={18} />
              Catalog dashboard
            </Link>
            <Link className="btn soft" to="/price-checks">
              <ListChecks aria-hidden="true" size={18} />
              Price checks
            </Link>
            <Link className="btn soft" to="/imports">
              <Import aria-hidden="true" size={18} />
              Import products
            </Link>
          </>
        )}
        <ManageGroups />
      </div>
      <h2>Price preferences</h2>
      <p>
        Choose which prices to include while you browse. Save your choices to use them next time.
      </p>
      <section className="card stack">
        <Preferences />
      </section>
    </div>
  )
}
