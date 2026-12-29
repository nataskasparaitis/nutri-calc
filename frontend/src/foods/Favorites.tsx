import { Clock3, Heart, LayoutGrid, Repeat2 } from "lucide-react"
import { useMutation, type Query } from "@tanstack/react-query"
import { api, cache, useRead, type ApiError } from "../api/client"
import { useContext } from "react"
import { Account, useAccount } from "../auth/session"
import { FavoriteHeart } from "../ui/FavoriteHeart"
import { Button } from "../ui/controls"
import type { Food } from "./food"
import { views, type View } from "./filters"

const viewIcons = { all: LayoutGrid, favorites: Heart, recent: Clock3, frequent: Repeat2 }

export function FoodViews({ view, choose }: { view: View; choose: (next: View) => void }) {
  return (
    <div role="group" aria-label="Food lists" className="food-views">
      {(Object.keys(views) as View[]).map((v) => (
        <Button
          key={v}
          icon={viewIcons[v]}
          className={v === view ? "soft" : "plain"}
          aria-pressed={v === view}
          onClick={() => choose(v)}
        >
          {views[v]}
        </Button>
      ))}
    </div>
  )
}

type Matches = Record<number, number>
export type Favorite = { id: number; item: Food }
export function useMemberships(items: Food[], active = true) {
  const id = useContext(Account)?.id ?? 0
  return useRead<{ memberships: Matches }>(
    id,
    "users/" + id + "/favorite_items/membership?item_ids=" + items.map((f) => f.id).join(","),
    !!id && active && items.length > 0,
  )
}

function isFoodPage(account: number, path: string) {
  return path.startsWith("items?") || path.startsWith("users/" + account + "/items/")
}

type Saved = { favorite_item: Favorite }

async function updateFoodPages(account: number, foodId: number, saved: Saved | undefined) {
  const pages = {
    queryKey: [account],
    predicate: ({ queryKey: [, key] }: Query) => isFoodPage(account, String(key)),
  }
  // Keep the current page in place so the same heart can undo the change.
  // A new search or page visit should still use the server's popularity order.
  cache.setQueriesData<{ items: Food[] }>({ ...pages, type: "active" }, (page) => {
    if (!page?.items.some((item) => item.id === foodId)) return page
    return {
      ...page,
      items: page.items.map((item) => {
        if (item.id !== foodId) return item
        const count = saved
          ? (saved.favorite_item.item.favorite_count ?? (item.favorite_count ?? 0) + 1)
          : Math.max(0, (item.favorite_count ?? 0) - 1)
        return { ...item, favorite_count: count }
      }),
    }
  })
  await cache.invalidateQueries({ ...pages, refetchType: "none" })
}

export function FavoriteButton({
  food,
  matches,
  onRemoved,
}: {
  food: Food
  matches?: Matches
  onRemoved?: () => void
}) {
  const { id } = useAccount()
  const path = "users/" + id + "/favorite_items"
  const saved = matches?.[food.id]
  const toggle = useMutation<Saved | undefined, ApiError>({
    mutationFn: () =>
      saved
        ? api<undefined>(path + "/" + saved, { method: "DELETE" })
        : api<Saved>(path, { method: "POST", body: { item_id: food.id } }),
    onSuccess: async (result) => {
      await updateFoodPages(id, food.id, result)
      if (saved) onRemoved?.()
    },
    onSettled: (_, error) =>
      cache.invalidateQueries({
        predicate: ({ queryKey: [account, key] }) => {
          if (account !== id) return false
          const url = String(key)
          return (
            error?.status === 404 ||
            url.startsWith(path) ||
            url === "items/" + food.id ||
            (!!error && isFoodPage(id, url))
          )
        },
      }),
  })
  const failed =
    toggle.error && (toggle.error.status !== 400 || !saved) && toggle.error.status !== 404
  return (
    <>
      <FavoriteHeart
        kind="food"
        count={food.favorite_count}
        name={food.name}
        saved={matches ? !!saved : undefined}
        busy={toggle.isPending}
        toggle={() => toggle.mutate()}
      />
      {failed && (
        <small role="alert" className="error">
          Couldn't change favorite. Try again.
        </small>
      )}
    </>
  )
}

export function DetailFavorite({ food }: { food: Food }) {
  const check = useMemberships([food])
  return check.error ? (
    <Button className="plain" onClick={() => void check.refetch()}>
      Retry favorites
    </Button>
  ) : (
    <FavoriteButton food={food} matches={check.data?.memberships} />
  )
}
