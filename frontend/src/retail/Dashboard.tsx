import { Link } from "react-router-dom"
import { useState } from "react"
import { ArrowLeft, Link2, CopyCheck, ListChecks } from "lucide-react"
import { useRead } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Button, Loading } from "../ui/controls"
import { RunForm } from "./RunForm"
import { RunCard } from "./RunCard"
import { Duplicates } from "./CatalogReports"
import { open, type Run } from "./catalog"
import "./dashboard.css"

export function Dashboard() {
  const [audit, setAudit] = useState(false)
  const { id } = useAccount()
  const result = useRead<{ runs: Run[] }>(id, "catalog_runs", true, 0, 5000)
  const refresh = () => void result.refetch()
  const runs = result.data?.runs ?? []
  const current = runs.filter(open)
  const past = runs.filter((r) => !open(r))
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
        <div className="catalog-layout">
          <div className="stack catalog-tools">
            <RunForm runs={runs} refresh={refresh} />
            <Button className="soft" aria-expanded={audit} onClick={() => setAudit(!audit)}>
              <CopyCheck size={18} />
              {audit ? "Hide duplicate report" : "Check for duplicates"}
            </Button>
            {audit && <Duplicates />}
          </div>
          <div className="stack catalog-history">
            <div className="row wrap spread">
              <h2>Open runs ({current.length})</h2>
              <small>Updates every 5 seconds</small>
            </div>
            {current.length === 0 && (
              <div className="card catalog-idle">
                <ListChecks size={22} />
                No open runs
              </div>
            )}
            {current.map((r) => (
              <RunCard key={r.id} run={r} refresh={refresh} />
            ))}
            {past.length > 0 && (
              <>
                <h2>Recent runs</h2>
                {past.map((r) => (
                  <RunCard key={r.id} run={r} refresh={refresh} />
                ))}
              </>
            )}
          </div>
        </div>
      )}
    </div>
  )
}
