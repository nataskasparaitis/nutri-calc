import { Link2 } from "lucide-react"
import { useState, useRef } from "react"
import { Button } from "../ui/controls"
import type { Recipe } from "./model"

export function SharedLink({ recipe }: { recipe: Recipe }) {
  const ref = useRef<HTMLInputElement>(null)
  const [status, set] = useState("")
  if (recipe.visibility !== "public")
    return <small className="muted">Private · Only you can view this recipe.</small>
  const url = window.location.origin + "/public/recipes/" + recipe.id
  async function copy() {
    try {
      await navigator.clipboard.writeText(url)
      set("Link copied")
    } catch {
      ref.current?.focus()
      ref.current?.select()
      set("Select Copy to share this link.")
    }
  }
  return (
    <div className="share-link">
      <label className="field">
        Public link
        <input readOnly ref={ref} value={url} onFocus={(e) => e.target.select()} />
      </label>
      <Button icon={Link2} className="soft" onClick={() => void copy()}>
        Copy link
      </Button>
      <small role="status">{status}</small>
    </div>
  )
}

export function Visibility({
  value,
  change,
  disabled,
  published,
}: {
  value: Recipe["visibility"]
  change: (v: Recipe["visibility"]) => void
  disabled: boolean
  published: boolean
}) {
  return (
    <div className="field">
      <label htmlFor="visibility">Who can view this recipe?</label>
      <select
        id="visibility"
        value={value}
        disabled={disabled}
        onChange={(e) => change(e.target.value === "public" ? "public" : "private")}
      >
        <option value="private">Private</option>
        <option value="public">Public</option>
      </select>
      <small>
        {value === "public"
          ? "Anyone can see your photo, description, ingredients and nutrition, even without an account."
          : published
            ? "Only you will have access. Other people will no longer see the recipe in their favorites."
            : "Only you can see this recipe."}
      </small>
    </div>
  )
}
