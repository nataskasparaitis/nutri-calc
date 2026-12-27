import type { BeginDrag } from "./useMealDrag"
import { useRef } from "react"
import { Link } from "react-router-dom"
import { Pencil, Trash2 } from "lucide-react"
import { RecipePhoto } from "../recipes/RecipePhoto"
import { FoodPhoto } from "../foods/FoodPhoto"
import { type Entry, entryName, amount, missing } from "./model"
import { portionLabel } from "./portionLabel"
import "./diaryRow.css"

type Props = {
  entry: Entry
  revealed: boolean
  begin: BeginDrag
  dragging: boolean
  busy: boolean
  suppressClick: { current: boolean }
  reveal: (visible: boolean) => void
  remove: () => void
}
export function DiaryRow({
  entry,
  revealed,
  reveal,
  remove,
  begin,
  dragging,
  busy,
  suppressClick,
}: Props) {
  const start = useRef<Pick<Touch, "clientX" | "clientY"> | undefined>(undefined)
  const name = entryName(entry)
  const gaps = missing(entry.nutrition)
  return (
    <div
      data-dragging={dragging || undefined}
      className={"diary-row" + (revealed ? " revealed" : "")}
      onKeyDown={(e) => {
        if (e.key === "Escape") reveal(false)
      }}
    >
      <Link
        className="row log"
        to={"/entries/" + entry.id + "?date=" + entry.eaten_on}
        title="Click to edit or drag to another meal"
        draggable={false}
        onDragStart={(e) => e.preventDefault()}
        onClick={(e) => {
          if (busy || (e.detail > 0 && suppressClick.current)) e.preventDefault()
        }}
        onMouseDown={(e) => {
          if (e.button === 0 && !e.metaKey && !e.ctrlKey && !e.shiftKey && !e.altKey)
            begin(entry, e, false)
        }}
        onTouchStart={(e) => {
          start.current = e.touches.length === 1 ? e.touches[0] : undefined
          if (start.current) begin(entry, start.current, true)
        }}
        onTouchCancel={() => {
          start.current = undefined
        }}
        onTouchEnd={(e) => {
          const origin = start.current
          start.current = undefined
          const point = e.changedTouches[0]
          if (!origin || !point || e.defaultPrevented || suppressClick.current) return
          const dx = point.clientX - origin.clientX
          if (Math.abs(dx) >= 40 && Math.abs(dx) > Math.abs(point.clientY - origin.clientY) * 1.5) {
            reveal(dx < 0)
          }
        }}
      >
        <span className="sr">Edit </span>
        {entry.recipe ? (
          <RecipePhoto recipe={entry.recipe} small />
        ) : (
          <FoodPhoto size="diary" source={entry.item?.image_url} />
        )}
        <div>
          <strong>{name}</strong>
          <br />
          <small>{portionLabel(entry)}</small>
          {gaps && <small className="missing">Missing {gaps}</small>}
        </div>
        <span className="log-energy">{amount(entry.nutrition?.calories, "kcal")}</span>
        <span className="entry-icon edit-icon" title="Edit portion" aria-hidden="true">
          <Pencil size={18} />
        </span>
      </Link>
      <button
        className="entry-icon delete-icon"
        type="button"
        aria-label={"Remove " + name + " from diary"}
        title="Remove entry"
        disabled={busy}
        onClick={remove}
      >
        <Trash2 size={18} aria-hidden="true" />
      </button>
    </div>
  )
}
