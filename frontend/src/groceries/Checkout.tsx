import { CheckCheck } from "lucide-react"
import { useMutation, useIsMutating } from "@tanstack/react-query"
import { api, type ApiError } from "../api/client"
import { Failure } from "../api/Failure"
import { Button } from "../ui/controls"

export type Selection = { count: number; revision: string }
export function Checkout({
  listPath,
  selection,
  busy,
  refresh,
  completed,
}: {
  listPath: string
  selection: Selection
  busy: boolean
  refresh: () => Promise<void>
  completed: () => void
}) {
  const checking = useIsMutating({ mutationKey: [listPath + "/grocery_items", "check"] })
  const finish = useMutation<unknown, ApiError, string>({
    mutationFn: (revision) => api(listPath + "/trips", { method: "POST", body: { revision } }),
    onSuccess: async () => {
      completed()
      await refresh()
    },
    onError: async (error) => {
      if (error.status === 409 || error.status === 404 || error.uncertain) await refresh()
    },
  })
  if (!selection.count && !finish.error) return null
  return (
    <div className="stack checkout">
      {selection.count > 0 && (
        <Button
          icon={CheckCheck}
          disabled={busy || checking > 0 || finish.isPending}
          onClick={() => finish.mutate(selection.revision)}
        >
          {finish.isPending ? "Completing…" : "Complete my trip · " + selection.count}
        </Button>
      )}
      {selection.count > 0 && (
        <small>Only the items you checked will move to purchase history.</small>
      )}
      {finish.error?.status === 409 ? (
        <p role="alert">Your checked items changed. Review the list before completing your trip.</p>
      ) : (
        <Failure error={finish.error} />
      )}
    </div>
  )
}
