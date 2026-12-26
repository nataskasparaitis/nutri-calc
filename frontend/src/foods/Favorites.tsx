import { Clock3, Heart, LayoutGrid, Repeat2 } from "lucide-react"
import { useMutation } from "@tanstack/react-query"
import { api, cache, useRead, type ApiError } from "../api/client"
import { useAccount } from "../auth/session"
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
  const { id } = useAccount()
  return useRead<{ memberships: Matches }>(
    id,
    "users/" + id + "/favorite_items/membership?item_ids=" + items.map((f) => f.id).join(","),
    active && items.length > 0,
  )
}

export function FavoriteButton({ food, matches }: { food: Food; matches?: Matches }) {
  const { id } = useAccount()
  const path = "users/" + id + "/favorite_items"
  const saved = matches?.[food.id]
  const toggle = useMutation<unknown, ApiError>({
    mutationFn: () =>
      saved
        ? api(path + "/" + saved, { method: "DELETE" })
        : api(path, { method: "POST", body: { item_id: food.id } }),
    onSettled: (_, error) =>
      cache.invalidateQueries({
        predicate: ({ queryKey: [account, key] }) => {
          if (account !== id) return false
          const url = String(key)
          return (
            error?.status === 404 ||
            url.startsWith(path) ||
            url.startsWith("items?") ||
            url === "items/" + food.id ||
            url.startsWith("users/" + id + "/items/")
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
