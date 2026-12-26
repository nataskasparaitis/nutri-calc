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

export function FavoriteHeart({ kind, name, saved, busy, toggle, count }: Props) {
  const total = count === undefined ? "" : `, ${count} ${count === 1 ? "favorite" : "favorites"}`
  return (
    <Button
      className="heart"
      aria-label={"Favorite " + kind + total}
      aria-description={name}
      aria-pressed={saved}
      title={saved ? "Remove from favorites" : "Save to favorites"}
      disabled={saved === undefined || busy}
      onClick={toggle}
    >
      <Heart aria-hidden="true" size={20} fill={saved ? "currentColor" : "none"} />
      {count !== undefined && <span aria-hidden="true">{count}</span>}
    </Button>
  )
}
