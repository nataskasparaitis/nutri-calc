import { Link, useLocation } from "react-router-dom"
import { useContext } from "react"
import { Account } from "../auth/session"
import { Heart } from "lucide-react"
import { useMutation } from "@tanstack/react-query"
import { api, cache, useRead, type ApiError } from "../api/client"
import { Button } from "../ui/controls"
import { useAccount } from "../auth/session"

type Props = { id: number; page?: { memberships: Record<number, number> } | null }
export function RecipeFavorite({ id, page }: Props) {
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
  return <SavedRecipe key={id} id={id} page={page} />
}
function SavedRecipe({ id, page }: Props) {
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
    onSettled: (_, error) =>
      cache.invalidateQueries({
        predicate: (q) =>
          q.queryKey[0] === user.id &&
          (String(q.queryKey[1]).startsWith(path) ||
            String(q.queryKey[1]).startsWith("public_recipes?") ||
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
      <Button
        className="soft"
        aria-pressed={!!favorite}
        disabled={(page === undefined ? !check.data : !page) || toggle.isPending}
        onClick={() => toggle.mutate()}
      >
        <Heart size={18} fill={favorite ? "currentColor" : "none"} />
        {favorite ? "Remove favorite" : "Favorite"}
      </Button>
      {toggle.error &&
        !(toggle.error.status === 400 && favorite) &&
        toggle.error.status !== 404 && (
          <p role="alert">Couldn’t change your favorite. Try again.</p>
        )}
    </>
  )
}
