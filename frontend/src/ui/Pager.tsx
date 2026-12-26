import { ChevronLeft, ChevronRight, Pencil } from "lucide-react"
import { useId, useRef, useState } from "react"
import type { Page } from "../api/client"
import { Button } from "./controls"
import "./pager.css"

type Navigation = { current: number; total: number; select: (page: number) => void }

function Nearby({ current, total, select }: Navigation) {
  const start = Math.max(1, current - 2)
  const end = Math.min(total, current + 2)
  const pages = Array.from({ length: end - start + 1 }, (_, i) => start + i)
  if (start > 1) pages.unshift(1)
  if (end < total) pages.push(total)
  return (
    <div className="pager-links">
      {pages.map((n, i) => (
        <span key={n}>
          {n > (pages[i - 1] ?? 0) + 1 && <span aria-hidden="true">…</span>}
          <Button
            className={n === current ? "" : "plain"}
            aria-current={n === current ? "page" : undefined}
            aria-label={"Page " + n}
            onClick={() => n !== current && select(n)}
          >
            {n}
          </Button>
        </span>
      ))}
    </div>
  )
}

// Pagers can sit inside a recipe or shopping form. Keep jump controls independent.
function Jump({ current, total, select }: Navigation) {
  const [editing, setEditing] = useState(false)
  const [error, setError] = useState(false)
  const input = useRef<HTMLInputElement>(null)
  const trigger = useRef<HTMLButtonElement>(null)
  const id = useId()
  function close() {
    setEditing(false)
    setError(false)
    trigger.current?.focus()
  }
  function go() {
    const raw = input.current?.value.trim() ?? ""
    const n = Number(raw)
    if (!/^\d+$/.test(raw) || n < 1 || n > total) {
      setError(true)
      input.current?.focus()
      return
    }
    close()
    if (n !== current) select(n)
  }
  return (
    <>
      <button
        ref={trigger}
        type="button"
        className="pager-jump"
        aria-label={`Go to page, ${current} of ${total}`}
        aria-expanded={editing}
        onClick={() => (editing ? close() : setEditing(true))}
      >
        <span aria-live="polite">{current + " of " + total}</span>
        <Pencil aria-hidden="true" size={15} />
      </button>
      {editing && (
        <div className="pager-entry">
          <label htmlFor={id}>Go to page</label>
          <input
            id={id}
            ref={input}
            inputMode="numeric"
            enterKeyHint="go"
            autoFocus
            autoComplete="off"
            aria-invalid={error}
            aria-describedby={error ? id + "-error" : undefined}
            onChange={() => setError(false)}
            onKeyDown={(e) => {
              if (e.nativeEvent.isComposing || !["Enter", "Escape"].includes(e.key)) return
              e.preventDefault()
              e.stopPropagation()
              if (e.key === "Escape") close()
              else go()
            }}
          />
          <Button onClick={go}>Go</Button>
          {error && (
            <small id={id + "-error"} role="alert" className="error">
              Enter a page from 1 to {total}.
            </small>
          )}
        </div>
      )}
    </>
  )
}
export function Pager({ page, select }: { page: Page; select: Navigation["select"] }) {
  const { current_page: current, total_pages: total } = page
  if (total <= 1 && current === 1) return null
  return (
    <div role="group" aria-label="Pagination" className="pager">
      <div className="pager-bar">
        <Button
          className="soft"
          aria-label="Previous"
          disabled={current <= 1}
          onClick={() => select(Math.max(1, Math.min(current - 1, total)))}
        >
          <ChevronLeft size={18} aria-hidden="true" />
          <span>Previous</span>
        </Button>
        {current <= total ? (
          <>
            <Nearby current={current} total={total} select={select} />
            <Jump key={current + "-" + total} current={current} total={total} select={select} />
          </>
        ) : (
          <span aria-live="polite">Page unavailable</span>
        )}
        <Button
          className="soft"
          aria-label="Next"
          disabled={current >= total}
          onClick={() => select(current + 1)}
        >
          <span>Next</span>
          <ChevronRight size={18} aria-hidden="true" />
        </Button>
      </div>
    </div>
  )
}
