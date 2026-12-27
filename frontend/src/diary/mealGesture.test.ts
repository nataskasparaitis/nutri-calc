import { afterEach, expect, it, vi } from "vitest"
import { trackMealGesture } from "./mealGesture"

const origin = { clientX: 120, clientY: 400 }
afterEach(() => {
  vi.useRealTimers()
})

it.each([
  [0, 40],
  [-50, 0],
])("leaves early motion (%d,%d) for scrolling or swiping", (dx, dy) => {
  vi.useFakeTimers()
  const preview = vi.fn(),
    finish = vi.fn()
  const clear = trackMealGesture(origin, true, preview, finish)
  try {
    const event = new Event("touchmove", { cancelable: true })
    Object.assign(event, {
      touches: [{ clientX: origin.clientX + dx, clientY: origin.clientY + dy }],
    })
    window.dispatchEvent(event)
    vi.advanceTimersByTime(600)
    expect(event.defaultPrevented).toBe(false)
    expect(preview).not.toHaveBeenCalled()
    expect(finish).not.toHaveBeenCalled()
  } finally {
    clear()
  }
})
it("cancels the hold on multitouch, loss of focus or unmount", () => {
  vi.useFakeTimers()
  const preview = vi.fn(),
    finish = vi.fn()
  for (const reason of ["touchstart", "touchcancel", "blur", "unmount"]) {
    const clear = trackMealGesture(origin, true, preview, finish)
    if (reason === "unmount") clear()
    else window.dispatchEvent(new Event(reason))
    vi.advanceTimersByTime(600)
    clear()
  }
  expect(preview).not.toHaveBeenCalled()
  expect(finish).not.toHaveBeenCalled()
})
