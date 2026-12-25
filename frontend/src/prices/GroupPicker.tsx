import { useState } from "react"
import { useAccount } from "../auth/session"
import { useRead, type Page } from "../api/client"
import { Failure } from "../api/Failure"
import { Pager } from "../ui/Pager"
import { Loading } from "../ui/controls"
export type Group = { id: number; name: string; unit: "kg" | "piece" | "litre" }
export function GroupPicker({
  choose,
  current,
  itemId,
}: {
  choose: (g?: Group) => void
  current?: Group
  itemId?: number
}) {
  const [page, select] = useState(1)
  const result = useRead<{ groups: Group[]; pagination: Page }>(
    useAccount().id,
    "alternative_groups?page=" + page + (itemId ? "&item_id=" + itemId : ""),
  )
  if (result.error) return <Failure error={result.error} retry={result.refetch} />
  if (!result.data) return <Loading />
  const { groups, pagination } = result.data
  if (!groups.length && !current) return <p>No reviewed groups available.</p>
  const options =
    current && !groups.some((g) => g.id === current.id) ? [current, ...groups] : groups
  return (
    <>
      <label className="field">
        Comparable group
        <select
          value={current?.id ?? ""}
          onChange={(e) => choose(groups.find((g) => g.id === +e.target.value))}
        >
          <option value="">Choose a group</option>
          {options.map((g) => (
            <option key={g.id} value={g.id}>
              {g.name} · per {g.unit}
            </option>
          ))}
        </select>
      </label>
      <Pager
        page={pagination}
        select={(n) => {
          choose()
          select(n)
        }}
      />
    </>
  )
}
