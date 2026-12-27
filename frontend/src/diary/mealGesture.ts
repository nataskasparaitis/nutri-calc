import { meals, type Meal } from "./model"

export type Point = { clientX: number; clientY: number }
export type Destination = Meal | null
const margin = 56

function mealAt({ clientX, clientY }: Point) {
  const value = document.elementFromPoint(clientX, clientY)?.closest<HTMLElement>("[data-meal]")
    ?.dataset.meal
  return value === "unassigned" ? null : meals.find((meal) => meal === value)
}

// Observe a single gesture. Leave vertical scrolling and quick horizontal swipes
// alone until a stationary hold activates touch dragging.
export function trackMealGesture(
  origin: Point,
  touch: boolean,
  preview: (point: Point, target?: Destination) => void,
  finish: (target?: Destination) => void,
) {
  const controller = new AbortController()
  const options = { signal: controller.signal, capture: true }
  let point = origin
  let active = false
  let travelled = false
  let frame = 0
  const hold = touch ? window.setTimeout(activate, 400) : undefined

  function clear() {
    controller.abort()
    window.clearTimeout(hold)
    cancelAnimationFrame(frame)
  }
  function cancel() {
    clear()
    if (active) finish()
  }
  function activate() {
    active = true
    preview(point, mealAt(point))
    frame = requestAnimationFrame(scroll)
  }
  function scroll() {
    const bottom = window.innerHeight - (touch ? 74 : 0)
    const topDistance = point.clientY - margin
    const bottomDistance = point.clientY - bottom + margin
    const delta = Math.min(0, topDistance) + Math.max(0, bottomDistance)
    if (travelled && delta) {
      window.scrollBy(0, Math.sign(delta) * Math.min(14, Math.ceil(Math.abs(delta) / 4)))
      preview(point, mealAt(point))
    }
    frame = requestAnimationFrame(scroll)
  }
  function move(next: Point, event: Event) {
    point = next
    if (!travelled) {
      travelled = Math.hypot(next.clientX - origin.clientX, next.clientY - origin.clientY) >= 8
      if (!travelled) return
    }
    if (!active) {
      if (touch) return clear()
      activate()
    }
    if (event.cancelable) event.preventDefault()
    preview(point, mealAt(point))
  }
  function end(last: Point | undefined, event: Event) {
    clear()
    if (!active) return
    if (event.cancelable) event.preventDefault()
    finish(travelled && last ? mealAt(last) : undefined)
  }

  window.addEventListener("blur", cancel, { signal: controller.signal })
  window.addEventListener(
    "keydown",
    (event) => {
      if (event.key === "Escape") cancel()
    },
    options,
  )
  if (touch) {
    window.addEventListener("touchstart", cancel, options)
    window.addEventListener("touchcancel", cancel, options)
    window.addEventListener(
      "touchmove",
      (event) => {
        const first = event.touches[0]
        if (event.touches.length !== 1 || !first) return cancel()
        move(first, event)
      },
      { ...options, passive: false },
    )
    window.addEventListener("touchend", (event) => end(event.changedTouches[0], event), {
      ...options,
      passive: false,
    })
  } else {
    window.addEventListener("mousemove", (event) => move(event, event), options)
    window.addEventListener("mouseup", (event) => end(event, event), options)
  }
  return clear
}
