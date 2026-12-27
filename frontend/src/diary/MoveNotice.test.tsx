import { fireEvent, render, screen } from "@testing-library/react"
import { afterEach, beforeEach, it, expect, vi } from "vitest"
import { MoveNotice } from "./MoveNotice"

beforeEach(() => {
  vi.useFakeTimers()
})
afterEach(() => {
  vi.unstubAllGlobals()
  vi.useRealTimers()
})

it("dismisses a successful move after five seconds, restarting when focus or hover ends", () => {
  const dismiss = vi.fn()
  render(
    <MoveNotice dismiss={dismiss} busy={false} autoHide>
      <button>Undo</button>
    </MoveNotice>,
  )
  const notice = screen.getByRole("status")
  const undo = screen.getByText("Undo")
  vi.advanceTimersByTime(4999)
  expect(dismiss).not.toHaveBeenCalled()
  fireEvent.focus(undo)
  vi.advanceTimersByTime(6000)
  vi.stubGlobal("matchMedia", () => ({ matches: true }))
  fireEvent.pointerMove(notice, { pointerType: "mouse" })
  fireEvent.blur(undo)
  vi.advanceTimersByTime(6000)
  expect(dismiss).not.toHaveBeenCalled()
  fireEvent.pointerLeave(notice)
  vi.advanceTimersByTime(5000)
  expect(dismiss).toHaveBeenCalledTimes(1)
})
it("ignores a stationary pointer and WebKit mouse events on touch-only screens", () => {
  const dismiss = vi.fn()
  render(
    <MoveNotice dismiss={dismiss} busy={false} autoHide>
      Moved
    </MoveNotice>,
  )
  const notice = screen.getByRole("status")
  vi.stubGlobal("matchMedia", () => ({ matches: true }))
  fireEvent.pointerEnter(notice, { pointerType: "mouse" })
  fireEvent.pointerMove(notice, { pointerType: "touch" })
  vi.stubGlobal("matchMedia", () => ({ matches: false }))
  fireEvent.pointerMove(notice, { pointerType: "mouse" })
  vi.advanceTimersByTime(5000)
  expect(dismiss).toHaveBeenCalledTimes(1)
})
it("does not expire an error or a replacement while saving", () => {
  const dismiss = vi.fn()
  const { rerender } = render(
    <MoveNotice dismiss={dismiss} busy={false} autoHide>
      Moved
    </MoveNotice>,
  )
  rerender(
    <MoveNotice dismiss={dismiss} busy autoHide={false}>
      Saving
    </MoveNotice>,
  )
  vi.advanceTimersByTime(10000)
  expect(screen.queryByLabelText("Dismiss")).toBeNull()
  rerender(
    <MoveNotice dismiss={dismiss} busy={false} autoHide={false}>
      Error
    </MoveNotice>,
  )
  vi.advanceTimersByTime(10000)
  expect(dismiss).not.toHaveBeenCalled()
  fireEvent.click(screen.getByLabelText("Dismiss"))
  expect(dismiss).toHaveBeenCalledTimes(1)
})

it("starts the timer even when a mouse moved over the pending notice", () => {
  const dismiss = vi.fn()
  vi.stubGlobal("matchMedia", () => ({ matches: true }))
  const { rerender } = render(
    <MoveNotice dismiss={dismiss} busy autoHide={false}>
      Saving
    </MoveNotice>,
  )
  fireEvent.pointerMove(screen.getByRole("status"), { pointerType: "mouse" })
  rerender(
    <MoveNotice dismiss={dismiss} busy={false} autoHide>
      Moved
    </MoveNotice>,
  )
  vi.advanceTimersByTime(5000)
  expect(dismiss).toHaveBeenCalledTimes(1)
})
