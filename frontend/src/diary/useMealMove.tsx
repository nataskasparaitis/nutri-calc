import { useMutation } from "@tanstack/react-query"
import { Undo2, X } from "lucide-react"
import { api, cache, type ApiError } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Button } from "../ui/controls"
import { type Entry, mealName } from "./model"

type Move = { entry: Entry; meal: Entry["meal"]; undo?: boolean }
export function useMealMove(entries: Entry[], onChange: () => void) {
  const { id } = useAccount()
  const move = useMutation<{ food_log_entry: Entry }, ApiError, Move>({
    mutationFn: ({ entry, meal }) =>
      api("users/" + id + "/food_log_entries/" + entry.id, { method: "PATCH", body: { meal } }),
    onSettled: async (result, error) => {
      if (result || error?.uncertain || error?.status === 404) {
        onChange()
        await cache.invalidateQueries({ queryKey: [id] })
      }
    },
  })
  const action = move.variables
  const current = entries.find((entry) => entry.id === action?.entry.id)
  const undo = move.isSuccess && action && !action.undo && current && current.meal === action.meal
  const notice = (move.isPending || move.error || undo) && (
    <div className="move-notice row" role="status">
      {move.isPending && "Moving portion…"}
      <Failure error={move.error} />
      {undo && (
        <>
          <span>Moved to {mealName(action.meal)}</span>
          <Button
            icon={Undo2}
            className="soft"
            onClick={() => move.mutate({ entry: current, meal: action.entry.meal, undo: true })}
          >
            Undo
          </Button>
        </>
      )}
      {!move.isPending && (
        <Button className="plain" aria-label="Dismiss" icon={X} onClick={move.reset} />
      )}
    </div>
  )
  return {
    notice,
    busy: move.isPending,
    move: (entry: Entry, meal: Entry["meal"]) => move.mutate({ entry, meal }),
  }
}
