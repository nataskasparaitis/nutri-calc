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
  const summary = useRead<Report>(id, base + "summary" + query)
  const history = useRead<{ history: Day[] }>(id, base + "history" + query)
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
      <div className="reports">
        <section className="card stack">
          {summary.isPending ? (
            <Loading />
          ) : summary.error ? (
            <Failure error={summary.error} retry={summary.refetch} />
          ) : (
            <Summary data={summary.data} />
          )}
        </section>
        <section className="card stack">
          {history.isPending ? (
            <Loading />
          ) : history.error ? (
            <Failure error={history.error} retry={history.refetch} />
          ) : (
            <History key={query} days={history.data.history} />
          )}
        </section>
      </div>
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
