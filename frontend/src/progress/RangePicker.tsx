import { CalendarDays } from "lucide-react"
import { useState } from "react"
import { Button, Field } from "../ui/controls"
import { last, valid, type Range } from "./range"

export function RangePicker({ value, choose }: { value: Range; choose: (r: Range) => void }) {
  const [draft, set] = useState<Range | null>(null)
  return (
    <div className="stack">
      <div role="group" aria-label="Period" className="row wrap">
        {[7, 30].map((days) => {
          const span = last(days)
          const active = !draft && value.from === span.from && value.to === span.to
          return (
            <Button
              key={days}
              className={active ? "soft" : "plain"}
              aria-pressed={active}
              onClick={() => {
                set(null)
                choose(span)
              }}
            >
              Last {days} days
            </Button>
          )
        })}
        <Button
          icon={CalendarDays}
          className="plain"
          aria-expanded={!!draft}
          onClick={() => set(draft ? null : value)}
        >
          Custom
        </Button>
      </div>
      {draft && (
        <form
          className="stack"
          onSubmit={(e) => {
            e.preventDefault()
            if (valid(draft)) {
              choose(draft)
              set(null)
            }
          }}
        >
          <div className="pair">
            {(["from", "to"] as const).map((key) => (
              <Field
                key={key}
                type="date"
                min="1000-01-01"
                max="9999-12-31"
                required
                label={key === "from" ? "From" : "To"}
                value={draft[key]}
                onChange={(e) => set({ ...draft, [key]: e.target.value })}
              />
            ))}
          </div>
          {!valid(draft) && (
            <p role="alert">Choose 1 to 366 days with the start on or before the end.</p>
          )}
          <Button disabled={!valid(draft)} type="submit">
            Apply dates
          </Button>
        </form>
      )}
      <p className="muted">
        {value.from} – {value.to}
      </p>
    </div>
  )
}
