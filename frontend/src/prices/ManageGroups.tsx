import { ArrowLeftRight, Plus } from "lucide-react"
import { useState } from "react"
import { useAccount } from "../auth/session"
import { cache, useRead, useWrite, type Page } from "../api/client"
import { Failure } from "../api/Failure"
import { GroupPicker, type Group } from "./GroupPicker"
import { Pager } from "../ui/Pager"
import { Button, Field, Dialog, Loading } from "../ui/controls"
import { FoodPhoto } from "../foods/FoodPhoto"
import { SearchList } from "../foods/SearchList"
import type { Food } from "../foods/food"
import { pack } from "./format"

type Member = { item: Food; brand: string; review: string }
function refresh() {
  void cache.invalidateQueries({
    predicate: (q) => String(q.queryKey[1]).startsWith("alternative_groups"),
  })
}
function Candidate({ group, done }: { group: Group; done: () => void }) {
  const [item, set] = useState<Food>()
  const add = useWrite("alternative_groups/" + group.id + "/add", "POST", () => {
    refresh()
    done()
  })
  const unit = {
    kg: "package_weight_grams",
    piece: "package_count",
    litre: "package_volume_ml",
  } as const
  if (!item) return <SearchList active choose={(_, food) => set(food)} />
  return (
    <form
      className="stack"
      onSubmit={(e) => {
        e.preventDefault()
        if (!add.isPending)
          add.mutate({ ...Object.fromEntries(new FormData(e.currentTarget)), item_id: item.id })
      }}
    >
      <div className="row product-summary">
        <FoodPhoto source={item.image_url} size="medium" />
        <strong>
          {item.name} · {pack(item)}
        </strong>
      </div>
      <Button className="plain" onClick={() => set(undefined)}>
        Change candidate
      </Button>
      {!item[unit[group.unit]] ? (
        <p role="alert">
          Cannot compare by {group.unit}. This pack is missing the required quantity.
        </p>
      ) : (
        <>
          <Field name="brand" label="Brand" required maxLength={255} pattern=".*\S.*" />
          <Field
            name="review"
            label="Variant and preparation"
            hint="Check that the cut and preparation match the group."
            required
            maxLength={255}
            pattern=".*\S.*"
          />
          <Failure error={add.error} />
          <Button type="submit" disabled={add.isPending}>
            Confirm substitute
          </Button>
        </>
      )}
    </form>
  )
}

function Members({ group }: { group: Group }) {
  const path = "alternative_groups/" + group.id
  const [adding, start] = useState(false)
  const [page, select] = useState(1)
  const result = useRead<{ members: Member[]; pagination: Page }>(
    useAccount().id,
    path + "?page=" + page,
  )
  const [item, set] = useState<Food>()
  const remove = useWrite(path + "/items/" + item?.id, "DELETE", () => {
    set(undefined)
    if (page > 1 && result.data?.members.length === 1) select(page - 1)
    refresh()
  })
  if (adding)
    return (
      <>
        <Button className="soft" onClick={() => start(false)}>
          Cancel addition
        </Button>
        <Candidate done={() => start(false)} group={group} />
      </>
    )
  return (
    <>
      <Button onClick={() => start(true)}>Add substitute</Button>
      {result.error ? (
        <Failure error={result.error} retry={result.refetch} />
      ) : !result.data ? (
        <Loading />
      ) : (
        <>
          {!result.data.members.length && <p>No substitutes yet.</p>}
          {result.data.members.map((m) => (
            <div key={m.item.id} role="group" aria-label={m.item.name + " · " + pack(m.item)}>
              <div className="row product-summary">
                <FoodPhoto source={m.item.image_url} size="diary" />
                <strong>
                  {m.item.name} · {pack(m.item)}
                </strong>
              </div>
              <p>
                {m.brand} · {m.review}
              </p>
              {item?.id === m.item.id ? (
                <div className="row wrap">
                  <Button disabled={remove.isPending} onClick={() => remove.mutate(undefined)}>
                    Confirm removal
                  </Button>
                  <Button className="plain" onClick={() => set(undefined)}>
                    Cancel
                  </Button>
                </div>
              ) : (
                <Button className="plain" onClick={() => set(m.item)}>
                  Remove from group
                </Button>
              )}
            </div>
          ))}
          <Failure error={remove.error} />
          <Pager page={result.data.pagination} select={select} />
        </>
      )}
    </>
  )
}
export function ManageGroups() {
  const [open, show] = useState(false)
  const [group, select] = useState<Group>()
  const [creating, create] = useState(false)
  const save = useWrite<{ group: Group }>("alternative_groups", "POST", (data) => {
    refresh()
    select(data.group)
    create(false)
  })
  if (!useAccount().admin) return null
  return (
    <>
      <Button icon={ArrowLeftRight} className="soft" onClick={() => show(true)}>
        Manage alternatives
      </Button>
      {open && (
        <Dialog title="Manage alternatives" close={() => show(false)}>
          <div className="stack">
            <p>
              Group comparable foods for price checks. Each keeps its own label, favorites and
              recipes.
            </p>
            {creating ? (
              <form
                className="stack"
                onSubmit={(e) => {
                  e.preventDefault()
                  if (!save.isPending)
                    save.mutate(Object.fromEntries(new FormData(e.currentTarget)))
                }}
              >
                <Field name="name" label="Group name" maxLength={100} required />
                <label className="field">
                  Compare by
                  <select name="unit">
                    {["kg", "litre", "piece"].map((u) => (
                      <option key={u}>{u}</option>
                    ))}
                  </select>
                </label>
                <Failure error={save.error} />
                <Button type="submit" disabled={save.isPending}>
                  Create group
                </Button>
                <Button className="plain" onClick={() => create(false)}>
                  Cancel
                </Button>
              </form>
            ) : (
              <>
                <GroupPicker current={group} choose={select} />
                <Button icon={Plus} className="plain" onClick={() => create(true)}>
                  New group
                </Button>
                {group && <Members key={group.id} group={group} />}
              </>
            )}
          </div>
        </Dialog>
      )}
    </>
  )
}
