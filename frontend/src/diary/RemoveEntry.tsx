import { Failure } from "../api/Failure"
import { useWrite, cache } from "../api/client"
import { useAccount } from "../auth/session"
import { Confirm } from "../ui/controls"
import { type Entry, entryName, mealName } from "./model"
import { portionLabel } from "./portionLabel"

export function RemoveEntry({
  entry,
  cancel,
  finish,
}: {
  entry: Entry
  cancel: () => void
  finish: () => void
}) {
  const { id } = useAccount()
  function refresh() {
    void cache.invalidateQueries({ queryKey: [id] })
    finish()
  }
  const remove = useWrite<void>("users/" + id + "/food_log_entries/" + entry.id, "DELETE", refresh)
  const check = remove.error?.status === 404 || remove.error?.uncertain
  return (
    <Confirm
      title={"Remove " + entryName(entry) + "?"}
      action={check ? "Refresh diary" : "Remove"}
      busy={remove.isPending}
      cancel={check ? refresh : cancel}
      confirm={check ? refresh : () => remove.mutate(undefined)}
    >
      <p>
        {portionLabel(entry)} · {mealName(entry.meal)} · {entry.eaten_on}
      </p>
      <Failure error={remove.error} />
    </Confirm>
  )
}
