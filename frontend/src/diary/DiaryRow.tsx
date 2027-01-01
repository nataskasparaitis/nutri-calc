import type { BeginDrag } from "./useMealDrag"
import { Link, useLocation } from "react-router-dom"
import { useAccount } from "../auth/session"
import { RowActions } from "../ui/RowActions"
import { RecipePhoto } from "../recipes/RecipePhoto"
import { FoodPhoto } from "../foods/FoodPhoto"
import { type Entry, entryName, amount, missing } from "./model"
import { portionLabel } from "./portionLabel"
import "./diaryRow.css"

type Props = {
  entry: Entry
  begin: BeginDrag
  dragging: boolean
  busy: boolean
  suppressClick: { current: boolean }
  remove: () => void
}
export function DiaryRow({ entry, remove, begin, dragging, busy, suppressClick }: Props) {
  const user = useAccount()
  const { search } = useLocation()
  const day = "?date=" + entry.eaten_on
  const edit = "/entries/" + entry.id + day
  const source = entry.recipe
    ? "/recipes/" + entry.recipe.id
    : entry.item
      ? "/foods/" + entry.item.id
      : undefined
  const destination = source ? source + day + (entry.meal ? "&meal=" + entry.meal : "") : edit
  const name = entryName(entry)
  const gaps = missing(entry.nutrition)
  return (
    <div data-dragging={dragging || undefined} className="action-row diary-row">
      <Link
        className="row log"
        to={destination}
        state={{ owner: user.id, origin: { kind: "diary", search: search || day } }}
        title={
          entry.recipe ? "View recipe or drag to another meal" : "View food or drag to another meal"
        }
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
          const touch = e.touches[0]
          if (e.touches.length === 1 && touch) begin(entry, touch, true)
        }}
      >
        {entry.recipe ? (
          <RecipePhoto recipe={entry.recipe} size="diary" />
        ) : (
          <FoodPhoto size="diary" source={entry.item?.image_url} />
        )}
        <div>
          <strong>{name}</strong>
          <br />
          <small>
            {portionLabel(entry)}
            {entry.estimated && " · Estimated nutrition"}
          </small>
          {gaps && <small className="missing">Missing {gaps}</small>}
        </div>
        <span className="log-energy">{amount(entry.nutrition?.calories, "kcal")}</span>
      </Link>
      <RowActions name={name} edit={edit} busy={busy} remove={remove} />
    </div>
  )
}
