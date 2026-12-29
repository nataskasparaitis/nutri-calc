import { Heart } from "lucide-react"
import { Button } from "./controls"
import "./favorite.css"

type Props = {
  kind: "food" | "recipe"
  name: string
  saved?: boolean
  busy: boolean
  toggle: () => void
  count?: number
}

export function FavoriteHeart({ kind, name, saved, busy, toggle, count = 0 }: Props) {
  const total = count > 0 ? `, ${count} ${count === 1 ? "favorite" : "favorites"}` : ""
  return (
    <Button
      className="heart"
      aria-label={"Favorite " + kind + total}
      aria-description={name}
      aria-pressed={saved}
      title={saved ? "Remove from favorites" : "Save to favorites"}
      disabled={saved === undefined}
      aria-disabled={busy || undefined}
      onClick={busy ? undefined : toggle}
    >
      <Heart aria-hidden="true" size={20} fill={saved ? "currentColor" : "none"} />
      {count > 0 && <span aria-hidden="true">{count}</span>}
    </Button>
  )
}
