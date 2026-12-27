import { labelUnit } from "../foods/food"
import { Identity } from "./Identity"
import { useState } from "react"
import { useMutation } from "@tanstack/react-query"
import { cache, type ApiError } from "../api/client"
import { Failure } from "../api/Failure"
import { Button, Dialog } from "../ui/controls"
import { keys, names } from "../diary/model"
import { FoodPhoto } from "../foods/FoodPhoto"
import { Source } from "../prices/OfferDetails"
import { pack, euro, conditions, when } from "../prices/format"
import { EditRow } from "./EditRow"
import { publish, type Row, type Selection } from "./publication"

function Product({ row }: { row: Row }) {
  const p = row.proposal
  const price = p?.price
  const details = (
    <>
      <div className="row">
        <FoodPhoto source={p?.image_url} size="picker" />
        <strong>{p?.name || "Row #" + row.id}</strong>
      </div>
      <div className="row spread wrap">
        <span>
          {row.state} · {p ? pack(p) : "No details"}
        </span>
        <Source url={p?.source_url || row.url} />
      </div>
      {p?.excluded && <small>{p.excluded}</small>}
      {price && (
        <div>
          Regular {euro(price.price_cents)}{" "}
          {(price.discount_price_cents ?? price.advertised_price_cents) != null && (
            <strong>
              {" "}
              · Offer {euro(price.discount_price_cents ?? price.advertised_price_cents)}
            </strong>
          )}
          <p>
            {conditions(price)} {price.valid_from && "From " + when(price.valid_from)}{" "}
            {price.valid_until && "Until " + when(price.valid_until)}
          </p>
        </div>
      )}
      {p && (row.state === "preview" || row.state === "published") && (
        <>
          <small>
            {p.unverified_label ? "Unit unconfirmed" : "Per 100 " + labelUnit(p)} ·{" "}
            {keys
              .map(
                (k) =>
                  names[k] +
                  " " +
                  ((p.unverified_label
                    ? p.unverified_label[k]
                    : p[`${k}_per_100${labelUnit(p)}`]) ?? "—"),
              )
              .join(" · ")}
          </small>
          {row.state === "preview" && (
            <span>
              {row.evidence?.conflicts.length
                ? "Review required · " + row.evidence.conflicts.join(", ")
                : row.evidence?.candidates[0]
                  ? "Possible match · " + row.evidence.candidates[0].name
                  : "No suggested match"}
            </span>
          )}
        </>
      )}
    </>
  )
  if (row.state !== "published") return details
  return (
    <details>
      <summary>
        {p?.name || "Row #" + row.id} · Published
        {p && " · " + pack(p)}
        {price && " · Regular " + euro(price.price_cents)}
      </summary>
      <div className="stack">{details}</div>
    </details>
  )
}
export function useReview(path: string) {
  const [chosen, set] = useState<Record<number, Selection>>({})

  const selected = Object.values(chosen)
  const confirm = useMutation<{ id: number; status: string }[], ApiError>({
    mutationFn: () => publish(path, selected),
    onSuccess: (results) => {
      set({})
      for (const r of results)
        if (r.status === "failed") set((old) => ({ ...old, [r.id]: chosen[r.id]! }))
      void cache.invalidateQueries()
    },
  })
  return { confirm, chosen, set, selected }
}
export function Review({
  rows,
  review,
  ready,
}: {
  rows: Row[]
  review: ReturnType<typeof useReview>
  ready: boolean
}) {
  const { confirm, chosen, set, selected } = review
  const [match, inspect] = useState<Row>()
  const [editor, edit] = useState<Row>()
  const [filter, show] = useState("all")
  const busy = confirm.isPending || !ready
  const results = confirm.data ?? []
  const attention = (row: Row) =>
    row.state === "failed" ||
    results.some((r) => r.id === row.id && r.status === "failed") ||
    (row.state === "preview" && !chosen[row.id] && !!row.evidence?.conflicts.length)
  const issues = rows.filter(attention)
  const other = rows.filter((r) => !attention(r))
  const pending = rows.filter((r) => r.state === "preview" && !chosen[r.id])
  const picked = rows.filter((r) => chosen[r.id])
  const visible =
    filter === "issues"
      ? issues
      : filter === "pending"
        ? pending
        : filter === "picked"
          ? picked
          : [...issues, ...other]
  const statuses = [...new Set(results.map((r) => r.status))]
  return (
    <>
      <div className="card stack">
        <label className="field">
          Show on this page
          <select value={filter} onChange={(event) => show(event.target.value)}>
            <option value="all">All rows ({rows.length})</option>
            <option value="issues">Conflicts or failures ({issues.length})</option>
            <option value="pending">Awaiting selection ({pending.length})</option>
            <option value="picked">Selected ({picked.length})</option>
          </select>
        </label>
        <strong>
          {selected.length} of 100 selected across all pages ·{" "}
          {visible.filter((row) => chosen[row.id]).length} shown
        </strong>
        <small>
          Confirm includes hidden selections. Unselected rows are skipped. A dash means the label
          value is unknown.
        </small>
        <Button
          disabled={busy || !selected.length || !!confirm.error?.uncertain}
          onClick={() => confirm.mutate()}
        >
          {!ready
            ? "Waiting for preview"
            : busy
              ? "Publishing…"
              : "Confirm import (" + selected.length + ")"}
        </Button>
        <Failure error={confirm.error} />
        {!!results.length && (
          <p role="status">
            {statuses
              .map((s) => s + " · " + results.filter((r) => r.status === s).length)
              .join(" / ")}
          </p>
        )}
      </div>
      {!visible.length && rows.length > 0 && (
        <Button className="plain" onClick={() => show("all")}>
          No matching rows here · Show all
        </Button>
      )}
      {visible.map((r) => (
        <article key={r.id} className="card stack">
          {attention(r) && (
            <strong className="review-warning">
              {r.state === "failed" ? "Preview failed" : "Needs review"}
            </strong>
          )}
          <Product row={r} />
          {r.proposal && (r.state === "preview" || r.state === "published") && (
            <Button
              className="plain"
              disabled={busy || (!chosen[r.id] && selected.length >= 100)}
              onClick={() => inspect(r)}
            >
              {r.state === "published" ? "Correct match" : "Compare identity"}
            </Button>
          )}
          {results.find((x) => x.id === r.id)?.status === "failed" && (
            <p role="alert">
              Couldn’t publish. Review the matching decision and corrections, then retry.
            </p>
          )}
          {r.state === "preview" && (
            <div className="row wrap">
              <Button
                className="soft"
                disabled={
                  busy ||
                  (!!r.evidence?.conflicts.length && !chosen[r.id]) ||
                  (!chosen[r.id] && selected.length >= 100)
                }
                onClick={() => edit(r)}
              >
                {chosen[r.id] ? "Edit selection" : "Review product"}
              </Button>
              {chosen[r.id] && (
                <Button
                  className="plain"
                  disabled={busy}
                  onClick={() => {
                    const next = { ...chosen }
                    delete next[r.id]
                    set(next)
                  }}
                >
                  Skip row
                </Button>
              )}
            </div>
          )}
        </article>
      ))}
      {match && (
        <Identity
          row={match}
          close={() => inspect(undefined)}
          done={(s) => {
            const next = { ...chosen }
            if (s) next[match.id] = { ...s, corrections: chosen[match.id]?.corrections ?? {} }
            else delete next[match.id]
            set(next)
            inspect(undefined)
          }}
        />
      )}
      {editor && (
        <Dialog title={editor.proposal!.name} close={() => edit(undefined)}>
          <EditRow
            row={editor}
            current={chosen[editor.id]}
            select={(s) => {
              set({ ...chosen, [s.id]: s })
              edit(undefined)
            }}
          />
        </Dialog>
      )}
    </>
  )
}
