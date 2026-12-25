import { useState } from "react"
import { useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { Dialog, Field, Button } from "../ui/controls"
import { SearchList } from "../foods/FoodPicker"
import { positive, type Food } from "../foods/food"
import { GroupPicker, type Group } from "../prices/GroupPicker"
import { pack } from "../prices/format"
export type Line = {
  id: number
  name: string
  purchased: boolean
  needs_review: boolean
  revision: string
  linked_name: string | null
  item_id: number | null
  alternative_group_id: number | null
  unit: string
  quantity: string
}
export function LinkGrocery({
  item,
  path,
  refresh,
}: {
  item: Line
  path: string
  refresh: () => Promise<void>
}) {
  const [snapshot, open] = useState<Line>()
  if (item.purchased) return null
  return (
    <>
      <Button
        className="plain"
        aria-label={(item.linked_name ? "Change link for " : "Link product to ") + item.name}
        onClick={() => open(item)}
      >
        {item.linked_name
          ? item.linked_name +
            " · " +
            Number(item.quantity) +
            " " +
            item.unit +
            (item.needs_review ? " · Check link" : "")
          : "Link product for pricing"}
      </Button>
      {snapshot && (
        <Picker
          initial={snapshot}
          changed={snapshot.revision !== item.revision}
          path={path + "/" + item.id + "/link"}
          done={() => {
            open(undefined)
            void refresh()
          }}
        />
      )}
    </>
  )
}
function Picker({
  initial,
  changed,
  path,
  done,
}: {
  initial: Line
  changed: boolean
  path: string
  done: () => void
}) {
  const [allow, toggle] = useState(false)
  const [food, set] = useState<Food>()
  const [group, select] = useState<Group>()
  const [amount, edit] = useState("1")
  const [unit, change] = useState("packs")
  const save = useWrite(path, "PATCH", done)
  const busy = save.isPending
  const stale = changed || save.error?.status === 409
  const quantity = positive(amount)
  const valid = quantity && (!["packs", "pieces"].includes(unit) || Number.isInteger(quantity))
  const target = allow ? group : food
  const units = ["packs"]
  if (food?.package_weight_grams || group?.unit === "kg") units.push("grams")
  if (food?.package_volume_ml || group?.unit === "litre") units.push("ml")
  if (food?.package_count || group?.unit === "piece") units.push("pieces")
  const close = () => {
    if (!busy) done()
  }
  return (
    <Dialog title={initial.name} close={close}>
      <div className="stack">
        {stale ? (
          <>
            <p role="alert">This line changed. Reopen it to use the latest version.</p>
            <Button onClick={close}>Reload list</Button>
          </>
        ) : (
          <>
            {initial.linked_name && (
              <div>
                <p>
                  {initial.linked_name} · {Number(initial.quantity)} {initial.unit}
                </p>
                <Button
                  className="plain"
                  disabled={busy}
                  onClick={() => save.mutate({ revision: initial.revision, unlink: true })}
                >
                  Remove link
                </Button>
              </div>
            )}
            <label className="row">
              <input
                type="checkbox"
                className="use-label"
                checked={allow}
                disabled={busy}
                onChange={(e) => {
                  toggle(e.target.checked)
                  set(undefined)
                  select(undefined)
                  change("packs")
                }}
              />
              Allow comparable alternatives
            </label>
            {allow ? (
              <GroupPicker
                current={group}
                choose={(g) => {
                  select(g)
                  change("packs")
                }}
              />
            ) : !food ? (
              <SearchList active choose={(_, f) => set(f)} />
            ) : (
              <>
                <strong>
                  {food.name} · {pack(food)}
                </strong>
                <Button
                  className="plain"
                  onClick={() => {
                    set(undefined)
                    change("packs")
                  }}
                >
                  Choose another product
                </Button>
              </>
            )}
            {target && (
              <>
                <div className="pair">
                  <Field
                    label="Quantity"
                    inputMode="decimal"
                    value={amount}
                    onChange={(e) => edit(e.target.value)}
                    error={!valid ? "Use a positive amount and whole packs or pieces." : undefined}
                  />
                  <label className="field">
                    Unit
                    <select value={unit} onChange={(e) => change(e.target.value)}>
                      {units.map((u) => (
                        <option key={u}>{u}</option>
                      ))}
                    </select>
                  </label>
                </div>
                <Button
                  disabled={busy || !valid}
                  onClick={() =>
                    save.mutate({
                      revision: initial.revision,
                      quantity,
                      unit,
                      ...(allow ? { alternative_group_id: target.id } : { item_id: target.id }),
                    })
                  }
                >
                  Save link
                </Button>
              </>
            )}
            <Failure error={save.error} />
          </>
        )}
      </div>
    </Dialog>
  )
}
