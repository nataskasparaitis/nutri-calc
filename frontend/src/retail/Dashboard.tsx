import { NutritionQueue } from "./NutritionQueue"
import { Link, useSearchParams } from "react-router-dom"
import { useState } from "react"
import { ArrowLeft, Link2, CopyCheck, ListChecks, ClipboardCheck } from "lucide-react"
import { useRead } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Button, Loading } from "../ui/controls"
import { RunForm } from "./RunForm"
import { RunCard } from "./RunCard"
import { PhotoIndexCard, type PhotoIndex } from "./PhotoIndexCard"
import { Duplicates } from "./CatalogReports"
import { open, type Run } from "./catalog"
import "./dashboard.css"

export function Dashboard() {
  const [params, setParams] = useSearchParams()
  return params.get("review") === "nutrition" ? (
    <NutritionQueue />
  ) : (
    <Runs review={() => setParams({ review: "nutrition" })} />
  )
}

function Runs({ review }: { review: () => void }) {
  const [audit, setAudit] = useState(false)
  const { id } = useAccount()
  const result = useRead<{
    runs: Run[]
    pending_nutrition?: number
    photo_index?: PhotoIndex | null
  }>(id, "catalog_runs", true, 0, 5000)
  const refresh = () => result.refetch()
  const runs = result.data?.runs ?? []
  const photos = result.data?.photo_index
  const current = runs.filter(open)
  const past = runs.filter((r) => !open(r))
  const tools = (
    <div key="tools" className="stack catalog-tools">
      <RunForm runs={runs} refresh={refresh} />
      <Button icon={ClipboardCheck} className="soft" onClick={review}>
        Review nutrition
        {result.data?.pending_nutrition ? " (" + result.data.pending_nutrition + ")" : ""}
      </Button>
      <Button className="soft" aria-expanded={audit} onClick={() => setAudit(!audit)}>
        <CopyCheck size={18} />
        {audit ? "Hide duplicate report" : "Check for duplicates"}
      </Button>
      {audit && <Duplicates />}
    </div>
  )
  const history = (
    <div key="history" className="stack catalog-history">
      <div className="row wrap spread">
        <h2>{photos ? "Catalog activity" : `Open runs (${current.length})`}</h2>
        <small>Updates every 5 seconds</small>
      </div>
      {current.length === 0 && !photos && (
        <div className="card catalog-idle">
          <ListChecks size={22} />
          No open runs
        </div>
      )}
      {current.map((r) => (
        <RunCard key={r.id} run={r} refresh={refresh} />
      ))}
      {photos && <PhotoIndexCard index={photos} refresh={refresh} />}
    </div>
  )
  return (
    <div className="catalog-dashboard stack">
      <Link to="/prices" className="catalog-back">
        <ArrowLeft size={17} />
        Stores &amp; offers
      </Link>
      <div className="row spread wrap">
        <h1>Catalog dashboard</h1>
        <div className="row wrap catalog-links">
          <Link to="/imports">
            <Link2 size={18} aria-hidden="true" /> Preview a link
          </Link>
          <Link to="/price-checks">
            <ListChecks size={18} aria-hidden="true" /> Price checks
          </Link>
        </div>
      </div>
      <Failure error={result.error} retry={refresh} />
      {!result.data && !result.error && <Loading />}
      {result.data && (
        <div className={"catalog-layout" + (current.length ? " has-open-runs" : "")}>
          {current.length ? [history, tools] : [tools, history]}
          {past.length > 0 && (
            <section className="stack catalog-past">
              <h2>Recent runs</h2>
              {past.map((run) => (
                <RunCard key={run.id} run={run} refresh={refresh} />
              ))}
            </section>
          )}
        </div>
      )}
    </div>
  )
}
