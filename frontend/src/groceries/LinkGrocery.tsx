import { Link2 } from "lucide-react"
import { useState } from "react"
import { useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { Dialog, Field, Button } from "../ui/controls"
import { FoodPhoto } from "../foods/FoodPhoto"
import { SearchList } from "../foods/SearchList"
import { positive } from "../foods/food"
import { GroupPicker, type Group } from "../prices/GroupPicker"
import { pack, type Pack } from "../prices/format"
export type Line = {
  id: number
  name: string
  discussion?: { count: number; preview: string | null } | null
  purchased: boolean
  checked_by?: string | null
  needs_review: boolean
  revision: string
  package?: Pack
  group_unit?: Group["unit"]
  removed_at?: string | null
  image_url?: string | null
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
        className={item.linked_name ? "plain" : "plain price-link"}
        title={item.linked_name ? "Change linked product" : "Link product for pricing"}
        aria-label={(item.linked_name ? "Change link for " : "Link product to ") + item.name}
        onClick={() => open(item)}
      >
        {item.linked_name ? (
          <>
            {item.image_url && <FoodPhoto size="diary" source={item.image_url} />}
            <span>
              {item.linked_name +
                " · " +
                Number(item.quantity) +
                " " +
                item.unit +
                (item.needs_review ? " · Check link" : "")}
            </span>
          </>
        ) : (
          <Link2 aria-hidden="true" size={18} />
        )}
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
  const linked = initial.linked_name && !initial.needs_review
  const [allow, toggle] = useState(Boolean(initial.alternative_group_id))
  const [food, set] = useState<
    (Pack & { id: number; name: string; image_url?: string | null }) | undefined
  >(
    linked && initial.item_id
      ? {
          id: initial.item_id,
          name: initial.linked_name!,
          image_url: initial.image_url,
          ...initial.package,
        }
      : undefined,
  )
  const [group, select] = useState<Group | undefined>(
    linked && initial.alternative_group_id && initial.group_unit
      ? { id: initial.alternative_group_id, name: initial.linked_name!, unit: initial.group_unit }
      : undefined,
  )
  const [amount, edit] = useState(linked ? String(Number(initial.quantity)) : "1")
  const [unit, setUnit] = useState(linked ? initial.unit : "packs")
  function change(next: string) {
    setUnit(next)
    edit("")
  }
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
                {!linked && <p>{initial.linked_name} · Choose a replacement for this link.</p>}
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
                <div className="row product-summary">
                  <FoodPhoto source={food.image_url} size="medium" />
                  <strong>
                    {food.name} · {pack(food)}
                  </strong>
                </div>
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
                    placeholder="Enter quantity"
                    value={amount}
                    onChange={(e) => edit(e.target.value)}
                    error={
                      amount && !valid
                        ? "Use a positive amount and whole packs or pieces."
                        : undefined
                    }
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
