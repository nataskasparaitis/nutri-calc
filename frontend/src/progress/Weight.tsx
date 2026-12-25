import { Scale } from "lucide-react"
import { useState } from "react"
import { useRead, cache, type Page } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Button, Loading } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { WeightEditor, type Measurement } from "./WeightEditor"

type Data = { weight_entries: Measurement[]; pagination: Page }

function Dots({ entries }: { entries: Measurement[] }) {
  const start = entries[0],
    end = entries.at(-1)
  if (!start || !end || start === end) return null
  const values = entries.map((e) => e.kilograms)
  const low = Math.min(...values),
    high = Math.max(...values)
  const offset = (e: Measurement) => Date.parse(e.measured_on) - Date.parse(start.measured_on)
  return (
    <figure className="weight-chart">
      <figcaption className="small muted">
        {start.measured_on} – {end.measured_on} · {low}–{high} kg
      </figcaption>
      <div aria-hidden="true">
        {entries.map((e) => (
          <span
            key={e.id}
            style={{
              left: (100 * offset(e)) / offset(end) + "%",
              bottom: (low === high ? 50 : (100 * (e.kilograms - low)) / (high - low)) + "%",
            }}
          />
        ))}
      </div>
    </figure>
  )
}

export function Weight() {
  const { id } = useAccount()
  const path = "users/" + id + "/weight_entries"
  const url = (page: number) => path + "?per_page=30&page=" + page
  const [page, select] = useState<number>()
  const [editing, edit] = useState<Measurement | null>()
  const first = useRead<Data>(id, url(1))
  const last = Math.max(first.data?.pagination.total_pages ?? 1, 1)
  const latest = useRead<Data>(id, url(last), !!first.data)
  const current = Math.min(page ?? last, last)
  const result = useRead<Data>(id, url(current), !!first.data)
  const error = first.error ?? latest.error ?? result.error
  const recent = latest.data?.weight_entries.at(-1)
  const data = result.data
  function refresh() {
    void cache.invalidateQueries({
      predicate: (q) => q.queryKey[0] === id && String(q.queryKey[1]).startsWith(path),
    })
  }
  return (
    <section className="card stack narrow weight">
      <div className="row wrap spread">
        <h2>{recent ? "Latest weight · " + recent.kilograms + " kg" : "Weight history"}</h2>
        <Button icon={Scale} onClick={() => edit(null)}>
          Record weight
        </Button>
      </div>
      {error ? (
        <Failure error={error} retry={refresh} />
      ) : !data || !latest.data ? (
        <Loading />
      ) : !recent ? (
        <p>Record a measurement to start tracking changes.</p>
      ) : (
        <>
          <small>Last measured on {recent.measured_on}. Only recorded dates are shown.</small>
          <Dots entries={data.weight_entries} />
          <table className="report">
            <thead>
              <tr>
                <th>Date</th>
                <th>Weight</th>
                <th>Action</th>
              </tr>
            </thead>
            <tbody>
              {data.weight_entries.map((e) => (
                <tr key={e.id}>
                  <th scope="row">{e.measured_on}</th>
                  <td>{e.kilograms} kg</td>
                  <td>
                    <Button
                      className="plain"
                      aria-label={"Edit " + e.measured_on}
                      onClick={() => edit(e)}
                    >
                      Edit
                    </Button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
          <Pager page={data.pagination} select={select} />
        </>
      )}
      {editing !== undefined && (
        <WeightEditor
          key={editing?.id ?? "new"}
          edit={edit}
          path={path}
          entry={editing}
          close={() => edit(undefined)}
          refresh={refresh}
          done={() => {
            edit(undefined)
            select(undefined)
            refresh()
          }}
        />
      )}
    </section>
  )
}
