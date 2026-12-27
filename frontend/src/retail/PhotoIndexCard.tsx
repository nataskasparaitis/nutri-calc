import { Images, RotateCw } from "lucide-react"
import { useMutation } from "@tanstack/react-query"
import { api, type ApiError } from "../api/client"
import { Failure } from "../api/Failure"
import { Button } from "../ui/controls"
import { duration, number, storeName } from "./catalog"

type StoreProgress = {
  source: string
  total: number
  indexed: number
  failed: number
  blocked: boolean
  retry_total?: number
  retried?: number
}

export type PhotoIndex = {
  state: "queued" | "running" | "completed" | "interrupted"
  retrying: boolean
  unsupported: number
  eta_seconds: number | null
  stores: StoreProgress[]
}

function StoreBreakdown({ index, retrying }: { index: PhotoIndex; retrying: boolean }) {
  return (
    <details className="photo-stores">
      <summary>By store</summary>
      {index.stores.map((row) => {
        const left = retrying
          ? (row.retry_total ?? 0) - (row.retried ?? 0)
          : row.total - row.indexed - row.failed
        return (
          <div className="photo-store" key={row.source}>
            <strong>{storeName(row.source)}</strong>
            <span>
              {number(row.indexed)} / {number(row.total)} indexed
            </span>
            {(left > 0 || row.failed > 0) && (
              <small>
                {row.blocked && "Requests refused · "}
                {number(row.failed)} {retrying ? "unresolved" : "failed"} · {number(left)}{" "}
                {retrying ? "retries left" : "remaining"}
              </small>
            )}
          </div>
        )
      })}
      {index.unsupported > 0 && (
        <small>Skipped {number(index.unsupported)} unsupported photo links.</small>
      )}
    </details>
  )
}

export function PhotoIndexCard({ index, refresh }: { index: PhotoIndex; refresh: () => void }) {
  const retry = useMutation<unknown, ApiError>({
    mutationFn: () => api("catalog_runs/retry_photos", { method: "POST", body: {} }),
    onSettled: refresh,
  })
  const { state, stores } = index
  const sum = (field: "indexed" | "failed" | "total" | "retry_total" | "retried") =>
    stores.reduce((count, row) => count + (row[field] ?? 0), 0)
  const indexed = sum("indexed")
  const failed = sum("failed")
  const left = sum("total") - indexed - failed
  const active = state === "queued" || state === "running"
  const retrying = active && index.retrying
  const total = retrying ? sum("retry_total") : sum("total")
  const checked = retrying ? sum("retried") : indexed + failed
  const stopped = !active && (state === "interrupted" || left > 0)
  const attention = stopped || (!active && failed > 0)
  const label = stopped
    ? "Incomplete"
    : attention
      ? "Finished with errors"
      : retrying && state === "running"
        ? "Retrying"
        : state
  return (
    <article
      aria-label="Photo indexing"
      className={"card catalog-run stack photo-index" + (active ? " open-run" : "")}
    >
      <div className="row wrap spread">
        <h3 className="row">
          <Images size={20} aria-hidden="true" />
          Photo indexing
        </h3>
        <span role="status" className={"catalog-state " + (attention ? "paused" : state)}>
          {label}
        </span>
      </div>
      {total > 0 && (
        <div className="catalog-meter">
          <div className="row wrap spread">
            <span>
              {number(checked)} of {number(total)} {retrying ? "retried" : "checked"}
            </span>
            <strong>{Math.floor((checked * 100) / total)}%</strong>
          </div>
          <progress
            aria-label={retrying ? "Retry progress" : "Photo indexing progress"}
            value={checked}
            max={total}
          />
          {!!index.eta_seconds && <small>About {duration(index.eta_seconds)} left</small>}
        </div>
      )}
      <dl className="photo-counts">
        <div>
          <dt>Indexed</dt>
          <dd>{number(indexed)}</dd>
        </div>
        <div>
          <dt>{retrying ? "Unresolved" : "Failed"}</dt>
          <dd className={failed ? "photo-failed" : ""}>{number(failed)}</dd>
        </div>
        <div>
          <dt>{retrying ? "Retries left" : "Remaining"}</dt>
          <dd>{number(total - checked)}</dd>
        </div>
      </dl>
      {stopped && (
        <p className="catalog-warning">
          Indexing stopped early. Resume the catalog index from the server to check any remaining
          photos.
        </p>
      )}
      {stores.some((row) => row.blocked) && (
        <p className="catalog-warning">
          A store refused requests. Wait for access to return before retrying.
        </p>
      )}
      <StoreBreakdown index={index} retrying={retrying} />
      {failed > 0 && !active && (
        <Button
          className="soft"
          icon={RotateCw}
          disabled={retry.isPending}
          onClick={() => retry.mutate()}
        >
          Retry failed photos ({number(failed)})
        </Button>
      )}
      <Failure error={retry.error} />
    </article>
  )
}
