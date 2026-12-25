import { useState } from "react"
import { useMutation } from "@tanstack/react-query"
import { ChevronDown, ChevronUp, Pause, Play } from "lucide-react"
import { api, type ApiError } from "../api/client"
import { Failure } from "../api/Failure"
import { Button } from "../ui/controls"
import { duration, live, number, reasons, storeName, tasks, type Run } from "./catalog"
import { RunEntries } from "./CatalogReports"

const outcomeLabels: Record<string, string> = {
  created: "new",
  linked: "linked",
  review: "to review",
  verified: "verified",
  other_source: "other source",
}
type Action = "pause" | "resume" | "cancel"

function RunControls({ run, refresh }: { run: Run; refresh: () => void }) {
  const [confirm, ask] = useState(false)
  const write = useMutation<unknown, ApiError, Action>({
    mutationFn: (action) =>
      api("catalog_runs/" + run.id + "/" + action, { method: "POST", body: {} }),
    onSettled: () => {
      ask(false)
      refresh()
    },
  })
  const waiting = write.isPending
  return (
    <>
      <div className="row wrap">
        {run.resumable ? (
          confirm ? (
            <>
              <span>Stop this run? Saved changes will remain.</span>
              <Button className="danger" disabled={waiting} onClick={() => write.mutate("cancel")}>
                Confirm cancellation
              </Button>
              <Button className="plain" disabled={waiting} onClick={() => ask(false)}>
                Back
              </Button>
            </>
          ) : (
            <>
              <Button className="soft" disabled={waiting} onClick={() => write.mutate("resume")}>
                <Play size={16} />
                Resume
              </Button>
              <Button className="plain" disabled={waiting} onClick={() => ask(true)}>
                Cancel run
              </Button>
            </>
          )
        ) : (
          <Button className="soft" disabled={waiting} onClick={() => write.mutate("pause")}>
            <Pause size={16} />
            Pause
          </Button>
        )}
      </div>
      <Failure error={write.error} />
    </>
  )
}

export function RunCard({ run, refresh }: { run: Run; refresh: () => void }) {
  const [expanded, toggle] = useState(false)
  const current = live(run)
  const active = current || run.state === "paused"
  const percent = run.total ? Math.floor((run.done / run.total) * 100) : 0
  const summary = Object.entries(run.counts)
    .filter(([key]) => key !== "pending")
    .map(([key, n]) => number(n) + " " + (outcomeLabels[key] || key))
    .join(" · ")
  const compact = !active && !run.failure && !run.counts.failed && !run.counts.review
  return (
    <article
      className={"card catalog-run stack" + (active ? " open-run" : "")}
      aria-label={storeName(run.source) + " run " + run.id}
    >
      <div className="row wrap spread">
        <h3>{storeName(run.source)}</h3>
        <span className={"catalog-state " + run.state}>
          {run.resumable && current ? "Interrupted" : run.state}
        </span>
      </div>
      <small>
        {tasks[run.operation]} · {run.dry_run ? "Preview" : "Apply"} · #{run.id}
        {run.updated_at && (
          <>
            {" "}
            ·{" "}
            <time dateTime={run.updated_at}>
              Updated{" "}
              {new Date(run.updated_at).toLocaleString(undefined, {
                dateStyle: "short",
                timeStyle: "short",
              })}
            </time>
          </>
        )}
      </small>
      {active && run.discovered && run.total > 0 && (
        <div className="catalog-meter">
          <div className="row wrap spread">
            <span>
              {number(run.done)} of {number(run.total)} checked
            </span>
            <strong>{percent}%</strong>
          </div>
          <progress
            aria-label={storeName(run.source) + " progress"}
            value={run.done}
            max={run.total}
          />
          {current && !run.resumable && !!run.eta_seconds && (
            <small>About {duration(run.eta_seconds)} left</small>
          )}
        </div>
      )}
      {!run.discovered && current && !run.resumable && (
        <p>
          {run.state === "queued" ? "Waiting for a worker" : "Finding listings…"}{" "}
          {run.total > 0 && number(run.total) + " found"}
        </p>
      )}
      {summary &&
        (compact ? (
          <details>
            <summary>Results · {number(run.done)} checked</summary>
            <p>{summary}</p>
          </details>
        ) : (
          <p className="catalog-summary">{summary}</p>
        ))}
      {run.discovered && !run.total && <p>No listings to check.</p>}
      {run.failure && (
        <p className="catalog-warning">
          {reasons[run.failure] || "Check this run before resuming."}
        </p>
      )}
      {(active || run.total > 0) && (
        <div className="row wrap spread">
          {active && <RunControls run={run} refresh={refresh} />}
          {run.total > 0 && (
            <Button className="plain" aria-expanded={expanded} onClick={() => toggle(!expanded)}>
              {expanded ? "Hide listings" : "View listings"}
              {expanded ? <ChevronUp size={17} /> : <ChevronDown size={17} />}
            </Button>
          )}
        </div>
      )}
      {expanded && (
        <RunEntries
          id={run.id}
          active={current}
          issues={!!(run.counts.review || run.counts.failed)}
        />
      )}
    </article>
  )
}
