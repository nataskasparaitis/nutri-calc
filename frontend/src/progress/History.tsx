import { ChartLine, Table2, BookOpen } from "lucide-react"
import { useState } from "react"
import { Link } from "react-router-dom"
import { amount, keys, names, type Nutrient, type Nutrition } from "../diary/model"
import { Button } from "../ui/controls"

export type Day = {
  entry_count?: number
  date: string
  totals: Nutrition
  missing_counts: Record<Nutrient, number>
  unknown_entries: number
}
const dateLabel = new Intl.DateTimeFormat("en-GB", { day: "2-digit", month: "short" })
const dayLabel = (date: string) => dateLabel.format(new Date(date + "T12:00"))
export function History({ days, averages }: { days: Day[]; averages: Nutrition }) {
  const [metric, select] = useState<Nutrient>("calories")
  const [table, toggle] = useState(false)
  const [date, inspect] = useState(days.at(-1)?.date)
  const selected = days.find((d) => d.date === date)
  const max = Math.max(1, ...days.map((d) => d.totals[metric] ?? 0))
  const coverage = days.every((d) => d.entry_count != null)
    ? days.filter((d) => d.entry_count).length
    : null
  function label(d: Day) {
    if (d.entry_count === 0) return "No entries"
    if (d.missing_counts[metric] && !d.totals[metric]) return "Unknown (partial)"
    return (
      amount(d.totals[metric], metric === "calories" ? "kcal" : "g") +
      (d.missing_counts[metric] ? " (partial)" : "")
    )
  }
  return (
    <>
      <div className="row spread wrap">
        <h2>Daily trend</h2>
        <Button icon={table ? ChartLine : Table2} className="soft" onClick={() => toggle(!table)}>
          {table ? "Show chart" : "Show table"}
        </Button>
      </div>
      <div className="field">
        <label htmlFor="trend-nutrient">Nutrient</label>
        <select
          id="trend-nutrient"
          value={metric}
          onChange={(e) => select(e.target.value as Nutrient)}
        >
          {keys.map((k) => (
            <option key={k} value={k}>
              {names[k]}
            </option>
          ))}
        </select>
      </div>
      <div>
        <strong>
          {names[metric]} · {amount(averages[metric], metric === "calories" ? "kcal" : "g")} daily
          average
        </strong>
        <p className="small muted">
          {coverage != null && (
            <>
              {coverage} of {days.length} days logged ·{" "}
            </>
          )}
          Includes every day in range.
        </p>
      </div>
      {table ? (
        <div className="report-scroll" tabIndex={0} role="region" aria-label="Daily values">
          <table className="report">
            <thead>
              <tr>
                <th>Date</th>
                <th>{names[metric]}</th>
              </tr>
            </thead>
            <tbody>
              {days.map((d) => (
                <tr key={d.date}>
                  <th scope="row">
                    <Link to={"/?date=" + d.date}>{d.date}</Link>
                  </th>
                  <td>{label(d)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ) : (
        <>
          <div
            className={days.length <= 7 ? "bars week" : "bars"}
            role="group"
            aria-label={names[metric] + " by day"}
          >
            {days.map((d, i) => (
              <button
                type="button"
                key={d.date}
                aria-label={dayLabel(d.date) + " " + d.date.slice(0, 4) + ", " + label(d)}
                aria-pressed={selected?.date === d.date}
                onClick={() => inspect(d.date)}
                ref={(node) => {
                  if (node && i === days.length - 1 && node.parentElement && selected === d)
                    node.parentElement.scrollLeft = node.parentElement.scrollWidth
                }}
              >
                <span>
                  {d.entry_count === 0 ? (
                    <strong aria-hidden="true">–</strong>
                  ) : !!d.missing_counts[metric] && !d.totals[metric] ? (
                    <strong aria-hidden="true">?</strong>
                  ) : (
                    <i
                      className={d.missing_counts[metric] ? "partial" : ""}
                      style={{ height: (100 * (d.totals[metric] ?? 0)) / max + "%" }}
                    />
                  )}
                </span>
                <small>{dayLabel(d.date)}</small>
              </button>
            ))}
          </div>
          {selected && (
            <div className="row spread wrap">
              <strong role="status">
                {selected.date} · {label(selected)}
              </strong>
              <Link className="icon-link" to={"/?date=" + selected.date}>
                <BookOpen aria-hidden="true" size={18} />
                Open diary
              </Link>
            </div>
          )}
        </>
      )}
    </>
  )
}
