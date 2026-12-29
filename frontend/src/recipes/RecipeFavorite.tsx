import { Link, useLocation } from "react-router-dom"
import { useContext } from "react"
import { FavoriteHeart } from "../ui/FavoriteHeart"
import { useMutation } from "@tanstack/react-query"
import { api, cache, useRead, type ApiError } from "../api/client"
import { Button } from "../ui/controls"
import { Account, useAccount } from "../auth/session"

type Matches = { memberships: Record<number, number> }
type Props = {
  id: number
  name: string
  count?: number
  page?: Matches | null
  onSaved?: (id: number, saved: boolean) => void
}

export function useRecipeMemberships(recipes: { id: number }[]) {
  const { id } = useAccount()
  const ids = recipes.map((r) => r.id).join(",")
  return useRead<Matches>(
    id,
    "users/" + id + "/favorite_recipes/membership?recipe_ids=" + ids,
    !!ids,
  )
}

export function RecipeFavorite(props: Props) {
  const { id } = props
  const user = useContext(Account)
  const { search } = useLocation()
  const query = new URLSearchParams(search)
  query.set("signin", "1")
  if (!user)
    return (
      <Link className="btn soft" to={"/public/recipes/" + id + "?" + query}>
        Sign in to favorite
      </Link>
    )
  return <SavedRecipe key={id} {...props} />
}
function SavedRecipe({ id, name, count, page, onSaved }: Props) {
  const user = useAccount()
  const path = "users/" + user.id + "/favorite_recipes"
  const check = useRead<{ favorite_id: number | null }>(
    user.id,
    path + "/membership?recipe_id=" + id,
    page === undefined,
  )
  const favorite = page === undefined ? check.data?.favorite_id : page?.memberships[id]
  const toggle = useMutation<unknown, ApiError>({
    mutationFn: () =>
      favorite
        ? api(path + "/" + favorite, { method: "DELETE" })
        : api(path, { method: "POST", body: { recipe_id: id } }),
    onSuccess: () => onSaved?.(id, !favorite),
    onSettled: (_, error) =>
      cache.invalidateQueries({
        predicate: (q) =>
          q.queryKey[0] === user.id &&
          (String(q.queryKey[1]).startsWith(path) ||
            ((!onSaved || error) && String(q.queryKey[1]).startsWith("public_recipes?")) ||
            error?.status === 404),
      }),
  })
  if (page === undefined && check.error)
    return (
      <Button className="plain" onClick={() => void check.refetch()}>
        Retry favorite status
      </Button>
    )
  return (
    <>
      <FavoriteHeart
        kind="recipe"
        name={name}
        count={count}
        saved={(page === undefined ? check.data : page) ? !!favorite : undefined}
        busy={toggle.isPending}
        toggle={() => toggle.mutate()}
      />
      {toggle.error &&
        !(toggle.error.status === 400 && favorite) &&
        toggle.error.status !== 404 && (
          <p role="alert">Couldn’t change your favorite. Try again.</p>
        )}
    </>
  )
}
