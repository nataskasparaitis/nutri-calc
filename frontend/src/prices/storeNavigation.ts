import { useLocation } from "react-router-dom"
import { useAccount } from "../auth/session"
import { diaryQuery } from "../diary/portion"

// The store URL carries only diary context. A private gallery search belongs
// to the account that opened Stores in this history entry.
export function useStoreNavigation() {
  const { search, state } = useLocation()
  const { id } = useAccount()
  const diary = diaryQuery(search)
  const gallery =
    state?.owner === id && typeof state.gallery === "string" && state.gallery.startsWith("?")
      ? state.gallery
      : diary

  return {
    foods: "/foods" + gallery,
    compare: (itemId: number) => ({
      to: "/prices/" + itemId + diary,
      state: { fromStores: true, owner: id, gallery },
    }),
  }
}
