import { Heart } from "lucide-react"
import { useMutation } from "@tanstack/react-query"
import { api, cache, useRead, type ApiError } from "../api/client"
import { Button } from "../ui/controls"
import { useAccount } from "../auth/session"

export function RecipeFavorite({ id }: { id: number }) {
  const user = useAccount()
  const path = "users/" + user.id + "/favorite_recipes"
  const check = useRead<{ favorite_id: number | null }>(
    user.id,
    path + "/membership?recipe_id=" + id,
  )
  const favorite = check.data?.favorite_id
  const toggle = useMutation<unknown, ApiError>({
    mutationFn: () =>
      favorite
        ? api(path + "/" + favorite, { method: "DELETE" })
        : api(path, { method: "POST", body: { recipe_id: id } }),
    onSettled: (_, error) =>
      cache.invalidateQueries({
        predicate: (q) =>
          q.queryKey[0] === user.id &&
          (String(q.queryKey[1]).startsWith(path) || error?.status === 404),
      }),
  })
  if (check.error)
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
        disabled={!check.data || toggle.isPending}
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
