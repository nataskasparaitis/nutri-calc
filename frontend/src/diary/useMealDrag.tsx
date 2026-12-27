import { useEffect, useRef, useState } from "react"
import { GripVertical } from "lucide-react"
import { entryName, mealName, type Entry } from "./model"
import { trackMealGesture, type Destination, type Point } from "./mealGesture"
import "./moveMeal.css"

export type BeginDrag = (entry: Entry, point: Point, touch: boolean) => void
type Drag = { entry: Entry; target?: Destination }

export function useMealDrag(drop: (entry: Entry, meal: Destination) => void, locked: boolean) {
  const [drag, show] = useState<Drag>()
  const cleanup = useRef<() => void>(undefined)
  const tag = useRef<HTMLDivElement>(null)
  const suppressClick = useRef(false)
  useEffect(() => () => cleanup.current?.(), [])
  const begin: BeginDrag = (entry, point, touch) => {
    cleanup.current?.()
    suppressClick.current = false
    if (locked) return
    let current: Drag | undefined
    cleanup.current = trackMealGesture(
      point,
      touch,
      (position, over) => {
        const target = entry.meal === over ? undefined : over
        if (!current || current.target !== target) {
          current = { entry, target }
          show(current)
        }
        if (tag.current) {
          const x = Math.min(Math.max(8, position.clientX - 95), window.innerWidth - 226)
          const y = Math.max(8, position.clientY - (touch ? 120 : 88))
          tag.current.style.transform = "translate3d(" + x + "px," + y + "px,0)"
        }
      },
      (target) => {
        suppressClick.current = true
        show(undefined)
        if (target !== undefined && target !== entry.meal) drop(entry, target)
      },
    )
  }
  return {
    drag,
    begin,
    suppressClick,
    overlay: (
      <div ref={tag} hidden={!drag} className="drag-label" aria-hidden="true">
        {drag && (
          <>
            <GripVertical size={21} />
            <div>
              <strong>{entryName(drag.entry)}</strong>
              <small>
                {drag.target === undefined
                  ? "Drag to another meal"
                  : "Move to " + mealName(drag.target)}
              </small>
            </div>
          </>
        )}
      </div>
    ),
  }
}
