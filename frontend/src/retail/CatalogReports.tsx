import { useState } from "react"
import { useRead, type Page } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Button, Loading } from "../ui/controls"
import { Pager } from "../ui/Pager"

type Group = { items: { id: number; name: string }[]; differences: string[] }
type Entry = {
  id: number
  external_id: string
  outcome: string
  name: string | null
  url: string | null
}

export function Duplicates() {
  const [page, select] = useState(1)
  const result = useRead<{ groups: Group[]; pagination: Page }>(
    useAccount().id,
    "catalog_runs/duplicates?per_page=10&page=" + page,
    true,
    0,
  )
  if (result.error) return <Failure error={result.error} retry={result.refetch} />
  if (!result.data) return <Loading />
  const { groups, pagination } = result.data
  return (
    <section className="card stack">
      <h2>Possible duplicates ({pagination.total_entries})</h2>
      <p className="catalog-note">
        Matching names and package sizes are clues. Compare labels before making any changes. This
        report never merges foods.
      </p>
      {!groups.length && <p>No possible duplicates on this page.</p>}
      {groups.map((g) => (
        <div key={g.items[0]?.id} className="catalog-group">
          {g.items.map((item) => (
            <p key={item.id}>
              <small>#{item.id}</small> {item.name}
            </p>
          ))}
          {g.differences.length > 0 && (
            <small>
              Different values for {g.differences.map((s) => s.replace("_per_100g", "")).join(", ")}
              .
            </small>
          )}
        </div>
      ))}
      <Pager page={pagination} select={select} />
    </section>
  )
}

export function RunEntries({
  id,
  active,
  issues,
}: {
  id: number
  active: boolean
  issues: boolean
}) {
  const [page, select] = useState(1)
  const [filter, only] = useState(issues)
  const result = useRead<{ entries: Entry[]; pagination: Page }>(
    useAccount().id,
    "catalog_runs/" + id + "?per_page=10&page=" + page + (filter ? "&filter=issues" : ""),
    true,
    0,
    active ? 5000 : false,
  )
  return (
    <div className="catalog-group stack">
      <div className="row wrap spread">
        <h3>Listings</h3>
        <Button
          className="plain"
          aria-pressed={filter}
          onClick={() => {
            only(!filter)
            select(1)
          }}
        >
          {filter ? "Show all" : "Only issues"}
        </Button>
      </div>
      {result.error ? (
        <Failure error={result.error} retry={result.refetch} />
      ) : !result.data ? (
        <Loading />
      ) : (
        <>
          {!result.data.entries.length && (
            <p>{filter ? "No issues to review." : "No listings here yet."}</p>
          )}
          {result.data.entries.map((entry) => (
            <div key={entry.id} className="catalog-entry">
              {entry.url?.startsWith("https://") ? (
                <a href={entry.url} target="_blank" rel="noreferrer">
                  {entry.name || entry.external_id}
                </a>
              ) : (
                <span>{entry.name || entry.external_id}</span>
              )}
              <small>{entry.outcome.replaceAll("_", " ")}</small>
            </div>
          ))}
          <Pager page={result.data.pagination} select={select} />
        </>
      )}
    </div>
  )
}
