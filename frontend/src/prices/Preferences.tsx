import { useAccount } from "../auth/session"
import { Inbox } from "./Inbox"
import { Watches } from "./Watches"
import { ManageGroups } from "./ManageGroups"
import { diaryQuery } from "../diary/portion"
import { Link, useLocation } from "react-router-dom"
import { Button, Field, Loading } from "../ui/controls"
import { Failure } from "../api/Failure"
import { defaults, label, programs, toggle, useMarket } from "./market"
import "./prices.css"

export function Preferences() {
  const { all, available, source, choice, change, selected } = useMarket()
  if (source.error) return <Failure error={source.error} retry={source.refetch} />
  if (!source.data) return <Loading />
  if (!all.length) return <p>No stores are available yet.</p>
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
        <small>
          Select specific stores or leave all unchecked to include every match. Deals only means
          other prices are unknown.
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
        <Button className="soft" onClick={() => change(defaults)}>
          Reset choices
        </Button>
      </div>
    </div>
  )
}
export function MarketSettings() {
  const { terms, selected, choice } = useMarket()
  return (
    <details className="card">
      <summary>Stores &amp; offers · {selected.length} selected</summary>
      <p>
        {choice.area || "All areas"} · {terms}
      </p>
      <Preferences />
    </details>
  )
}
export function Prices() {
  return (
    <div className="narrow stack">
      <Link to={"/foods" + diaryQuery(useLocation().search)}>Back to foods</Link>
      <h1>Stores &amp; offers</h1>
      <div className="market-grid">
        {useAccount().admin && (
          <>
            <Link className="btn soft" to="/price-checks">
              Price checks
            </Link>
            <Link className="btn soft" to="/imports">
              Import products
            </Link>
          </>
        )}
        <ManageGroups />
      </div>
      <Inbox />
      <Watches />
      <p>Choose which prices to include while you browse. Choices reset on reload or sign-out.</p>
      <section className="card stack">
        <Preferences />
      </section>
    </div>
  )
}
