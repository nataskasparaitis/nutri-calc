import { BellPlus } from "lucide-react"
import { useState } from "react"
import { cache, useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { Button, Field, Dialog } from "../ui/controls"
import { label, useMarket } from "./market"
import { cents, type Pack } from "./format"
type Target = Pack & { id: number; name: string; unit?: string }
export type Watch = {
  id: number
  target: Target
  area: string | null
  store_id: number | null
  cards: string
  coupons: string
  target_cents: number | null
  unit: string
  paused: boolean
}
export function refreshWatches() {
  void cache.invalidateQueries({
    predicate: (q) => /^price_(watches|notifications)/.test(String(q.queryKey[1])),
  })
}
function WatchForm({
  target,
  watch,
  close,
  done,
}: {
  target: Target
  watch?: Watch
  close: () => void
  done: () => void
}) {
  const { choice, eligibility, all, terms, selected } = useMarket()
  const [store, setStore] = useState(
    String(watch ? (watch.store_id ?? "") : selected.length === 1 ? (selected[0]?.id ?? "") : ""),
  )
  const [area, select] = useState((watch ? watch.area : choice.area) ?? "")
  const [mode, setMode] = useState(watch?.target_cents ? "price" : "sale")
  const [amount, edit] = useState(watch?.target_cents ? (watch.target_cents / 100).toFixed(2) : "")
  const [saved, keep] = useState(!!watch)
  const [unit, change] = useState(watch?.unit ?? target.unit ?? "pack")
  const units = [
    "pack",
    target.unit,
    target.package_weight_grams && "kg",
    target.package_count && "piece",
    target.package_volume_ml && "litre",
  ].filter(Boolean)
  const save = useWrite(
    watch ? "price_watches/" + watch.id : "price_watches",
    watch ? "PATCH" : "POST",
    () => {
      refreshWatches()
      done()
    },
  )
  const valid = mode === "sale" || !!cents(amount)
  return (
    <Dialog
      title={watch ? "Edit price watch" : "Watch price"}
      close={() => {
        if (!save.isPending) close()
      }}
    >
      <form
        className="stack"
        onSubmit={(e) => {
          e.preventDefault()
          if (!valid || save.isPending) return
          save.mutate({
            ...(watch
              ? {}
              : target.unit
                ? { alternative_group_id: target.id }
                : { item_id: target.id }),
            store_id: store ? Number(store) : null,
            area,
            unit,
            target_cents: mode === "price" ? cents(amount) : null,
            cards: saved ? watch?.cards : (eligibility.get("cards") ?? ""),
            coupons: saved ? watch?.coupons : (eligibility.get("coupons") ?? ""),
          })
        }}
      >
        <strong>{target.name}</strong>
        <label className="field">
          Notify me about
          <select value={mode} onChange={(e) => setMode(e.target.value)}>
            <option value="sale">A new discount</option>
            <option value="price">A price at or below my target</option>
          </select>
        </label>
        {mode === "price" && (
          <div className="pair">
            <Field
              label="Target (€)"
              inputMode="decimal"
              value={amount}
              onChange={(e) => edit(e.target.value)}
              error={amount && !valid ? "Use a positive price with up to two decimals." : undefined}
            />
            <label className="field">
              Per
              <select value={unit} onChange={(e) => change(e.target.value)}>
                {units.map((u) => (
                  <option key={String(u)}>{u}</option>
                ))}
              </select>
            </label>
          </div>
        )}
        <label className="field">
          Watch area
          <select
            value={area}
            onChange={(e) => {
              select(e.target.value)
              setStore("")
            }}
          >
            <option value="">All areas</option>
            {[...new Set(all.map((s) => s.area))].filter(Boolean).map((a) => (
              <option key={a}>{a}</option>
            ))}
          </select>
        </label>
        <label className="field">
          Watch store
          <select value={store} onChange={(e) => setStore(e.target.value)}>
            <option value="">All stores in this area</option>
            {all
              .filter((s) => !area || s.area === area)
              .map((s) => (
                <option key={s.id} value={s.id}>
                  {label(s)}
                </option>
              ))}
          </select>
        </label>
        {watch && (
          <label className="row">
            <input
              type="checkbox"
              className="use-label"
              checked={saved}
              onChange={(e) => keep(e.target.checked)}
            />
            Keep saved loyalty choices
          </label>
        )}
        <small>
          Saved with this watch ·{" "}
          {saved && watch
            ? [watch.cards, watch.coupons].filter(Boolean).join(", ") || "No card or coupon"
            : terms}
        </small>
        <Failure error={save.error} />
        <Button type="submit" disabled={!valid || save.isPending || save.error?.uncertain}>
          Save watch
        </Button>
      </form>
    </Dialog>
  )
}
export function WatchButton({ target, watch }: { target: Target; watch?: Watch }) {
  const [open, show] = useState(false)
  const [success, set] = useState(false)
  return (
    <>
      <Button
        icon={BellPlus}
        className="soft"
        onClick={() => {
          set(false)
          show(true)
        }}
      >
        {watch ? "Edit watch" : "Watch price"}
      </Button>
      {success && <small role="status">Watch saved</small>}
      {open && (
        <WatchForm
          target={target}
          watch={watch}
          done={() => {
            show(false)
            set(true)
          }}
          close={() => show(false)}
          key={target.id}
        />
      )}
    </>
  )
}
