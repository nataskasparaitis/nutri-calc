import { Apple, Scale } from "lucide-react"
import { Weight } from "./Weight"
import { Button } from "../ui/controls"
import { useSearchParams } from "react-router-dom"
import { useRead } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { keys, names, amount, type Nutrition } from "../diary/model"
import { Loading } from "../ui/controls"
import { History, type Day } from "./History"
import { RangePicker } from "./RangePicker"
import { rangeFor } from "./range"
import "./progress.css"

type Report = Omit<Day, "date"> & { days: number; daily_averages: Nutrition }

function Summary({ data }: { data: Report }) {
  return (
    <>
      <h2>
        Nutrition over {data.days} {data.days === 1 ? "day" : "days"}
      </h2>
      <table className="report">
        <thead>
          <tr>
            <th>Nutrient</th>
            <th>Total</th>
            <th>Daily avg.</th>
          </tr>
        </thead>
        <tbody>
          {keys.map((k) => {
            const unit = k === "calories" ? "kcal" : "g"
            return (
              <tr key={k}>
                <th scope="row">{names[k]}</th>
                <td>
                  {amount(data.totals[k], unit)}
                  {data.missing_counts[k] > 0 && " (partial)"}
                </td>
                <td>{amount(data.daily_averages[k], unit)}</td>
              </tr>
            )
          })}
        </tbody>
      </table>
      <small className="muted">
        Averages include days without logs.
        {data.unknown_entries > 0 &&
          " " +
            data.unknown_entries +
            " entries have missing nutrition. Partial totals include known amounts only."}
      </small>
    </>
  )
}

function NutritionProgress() {
  const [params, update] = useSearchParams()
  const { id } = useAccount()
  const range = rangeFor(params)
  const query = "?" + new URLSearchParams(range)
  const base = "users/" + id + "/nutrition/"
  const report = useRead<{ history: Day[]; summary: Report }>(
    id,
    base + "history" + query + "&summary=true",
  )
  return (
    <>
      <RangePicker
        key={query}
        value={range}
        choose={(r) => {
          const next = new URLSearchParams(params)
          next.set("from", r.from)
          next.set("to", r.to)
          void update(next)
        }}
      />
      {report.isPending ? (
        <Loading />
      ) : report.error ? (
        <Failure error={report.error} retry={report.refetch} />
      ) : (
        <div className="reports">
          <section className="card stack">
            <History
              key={query}
              days={report.data.history}
              averages={report.data.summary.daily_averages}
            />
          </section>
          <section className="card stack">
            <Summary data={report.data.summary} />
          </section>
        </div>
      )}
    </>
  )
}

export function Progress() {
  const [params, update] = useSearchParams()
  const weight = params.get("view") === "weight"
  return (
    <div className="stack">
      <h1>Progress</h1>
      <div className="row wrap" role="group" aria-label="Progress views">
        {["Nutrition", "Weight"].map((label, i) => (
          <Button
            key={label}
            icon={i ? Scale : Apple}
            aria-pressed={weight === !!i}
            className={weight === !!i ? "soft" : "plain"}
            onClick={() => {
              const next = new URLSearchParams(params)
              if (i) next.set("view", "weight")
              else next.delete("view")
              void update(next)
            }}
          >
            {label}
          </Button>
        ))}
      </div>
      {weight ? <Weight /> : <NutritionProgress />}
    </div>
  )
}
