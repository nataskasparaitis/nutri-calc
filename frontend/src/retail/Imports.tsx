import { ArrowLeft, LayoutDashboard, Eye } from "lucide-react"
import { useEffect, useState } from "react"
import { Link, useNavigate, useParams, useSearchParams } from "react-router-dom"
import { useMutation } from "@tanstack/react-query"
import { api, ApiError, cache, useRead, useWrite, type Page } from "../api/client"
import { useAccount } from "../auth/session"
import { Failure } from "../api/Failure"
import { Loading, Button, Field, Empty } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { label, useMarket } from "../prices/market"
import { Review, useReview } from "./Review"
import type { Row } from "./publication"

type Job = {
  id: number
  store_id: number
  url: string
  state: string
  retryable: boolean
  complete: boolean
  counts: Record<string, number>
}
type Preview = { import: Job; rows: Row[]; pagination: Page }
type RecentJob = Pick<Job, "id" | "store_id" | "state" | "url"> & { created_at: string }
function RecentImports() {
  const { id } = useAccount()
  const { all } = useMarket()
  const result = useRead<{ imports: RecentJob[] }>(id, "retail_imports", true, 0)
  if (result.error) return <Failure error={result.error} retry={result.refetch} />
  if (!result.data) return <Loading />
  if (!result.data.imports.length) return null
  return (
    <section className="card stack">
      <h2>Recent previews</h2>
      {result.data.imports.map((job) => {
        const store = all.find((s) => s.id === job.store_id)
        return (
          <Link key={job.id} to={"/imports/" + job.id} className="stack preview-link">
            <strong>
              {store ? label(store) : "Store #" + job.store_id} · #{job.id}
            </strong>
            <small>
              {job.state} · {new Date(job.created_at).toLocaleString("en-GB")}
            </small>
            <small>{job.url}</small>
          </Link>
        )
      })}
    </section>
  )
}

function Start() {
  const navigate = useNavigate()
  const { all, source } = useMarket()
  const [storeId, choose] = useState("")
  const [url, set] = useState("")
  const [limit, change] = useState(5)
  const store = all.find((s) => s.id === Number(storeId) && s.imports_available)
  const create = useMutation<{ import: Job }, ApiError>({
    mutationFn: async () => {
      const input = { store_id: Number(storeId), url: url.trim() }
      const check = await api<{ supported: boolean }>("retail/validate", {
        method: "POST",
        body: input,
      })
      if (!check.supported)
        throw new ApiError(400, { url: "Use a supported link from the chosen store." })
      return api("retail_imports", { method: "POST", body: { ...input, max_products: limit } })
    },
    onSuccess: (data) => void navigate("/imports/" + data.import.id),
  })
  if (source.error) return <Failure error={source.error} retry={source.refetch} />
  if (!source.data) return <Loading />
  return (
    <form
      className="card stack"
      onSubmit={(e) => {
        e.preventDefault()
        if (store && url.trim() && !create.isPending) create.mutate()
      }}
    >
      <label className="field">
        Import from
        <select
          required
          disabled={create.isPending}
          value={storeId}
          onChange={(e) => {
            choose(e.target.value)
            set("")
            create.reset()
          }}
        >
          <option value="">Select a store and area</option>
          {all
            .filter((s) => s.imports_available)
            .map((s) => (
              <option key={s.id} value={s.id}>
                {label(s)}
              </option>
            ))}
        </select>
      </label>
      {store && (
        <>
          <small>
            {store.coverage === "promotions"
              ? "Advertised deals only. A missing deal tells us nothing about the regular price."
              : "Online catalog. Use a product or supported category link."}
          </small>
          <Field
            label="Store link"
            type="url"
            required
            maxLength={2048}
            value={url}
            onChange={(e) => {
              set(e.target.value)
              create.reset()
            }}
            disabled={create.isPending}
            error={create.error?.field("url")}
          />
          <label className="field">
            Preview size
            <select
              value={limit}
              disabled={create.isPending}
              onChange={(e) => change(Number(e.target.value))}
            >
              <option value="5">Try five products</option>
              <option value="500">Full selection (up to 500)</option>
            </select>
          </label>
          {!create.error?.field("url") && <Failure error={create.error} />}
          <Button
            icon={Eye}
            type="submit"
            disabled={!url.trim() || create.isPending || create.error?.uncertain}
          >
            Start preview
          </Button>
        </>
      )}
    </form>
  )
}

function JobStatus({ id }: { id: number }) {
  const { id: user } = useAccount()
  const { all } = useMarket()
  const path = "retail_imports/" + id
  const review = useReview(path)
  const [params, select] = useSearchParams()
  const page = Number(params.get("page"))
  const [poll, tick] = useState(true)
  const result = useRead<Preview>(
    user,
    path + "?page=" + (Number.isSafeInteger(page) && page > 0 ? page : 1),
    true,
    0,
    poll ? 4000 : false,
  )
  const job = result.data?.import
  const running = job?.state === "queued" || job?.state === "running"
  useEffect(() => {
    if (job && !running) tick(false)
  }, [job, running])
  const retry = useWrite(path + "/retry_failed", "POST", () => {
    tick(true)
    void cache.invalidateQueries({ queryKey: [user] })
  })
  if (result.error) return <Failure error={result.error} retry={result.refetch} />
  if (!result.data || !job) return <Loading />
  const store = all.find((s) => s.id === job.store_id)
  const { rows, pagination } = result.data
  const failed = job.counts.failed ?? 0
  return (
    <>
      <div className="card stack">
        <h2>
          {store && label(store)} · #{id}
        </h2>
        <p role="status">
          {job.state} ·{" "}
          {Object.entries(job.counts)
            .map(([state, n]) => n + " " + state)
            .join(" · ") || "No rows yet"}
        </p>
        {!job.complete && !running && (
          <small>Coverage is partial. The source or preview limit may exclude some products.</small>
        )}
        {job.retryable &&
          (failed > 0 || job.state === "failed" || running || !pagination.total_entries) && (
            <Button disabled={retry.isPending} onClick={() => retry.mutate({})}>
              {running ? "Resume interrupted preview" : "Retry failed products"}
            </Button>
          )}
        <Failure error={retry.error} />
        <Link className="icon-link" to="/imports">
          <ArrowLeft aria-hidden="true" size={18} />
          All previews
        </Link>
      </div>
      <Review review={review} rows={rows} ready={job.state === "ready"} />
      <Pager page={pagination} select={(n) => select({ page: String(n) })} />
    </>
  )
}
export function Imports() {
  const { id } = useParams()
  if (!useAccount().admin) return <Empty title="Page not found" />
  return (
    <div className="narrow stack">
      <div className="row wrap spread">
        <Link className="icon-link" to="/prices">
          <ArrowLeft aria-hidden="true" size={18} />
          Stores &amp; offers
        </Link>
        <Link className="icon-link" to="/catalog">
          <LayoutDashboard aria-hidden="true" size={18} />
          Catalog dashboard
        </Link>
      </div>
      <h1>Import preview</h1>
      <p>Previews leave the catalog and prices unchanged until you confirm.</p>
      {!id ? (
        <>
          <Start />
          <RecentImports />
        </>
      ) : /^[1-9]\d*$/.test(id) && Number.isSafeInteger(+id) ? (
        <JobStatus key={id} id={+id} />
      ) : (
        <Empty title="Preview unavailable" />
      )}
    </div>
  )
}
