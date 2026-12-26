import { displayName } from "../foods/displayName"
import { EstimateSource } from "../foods/EstimateSource"
import { ArrowLeft, Check, ExternalLink, X } from "lucide-react"
import { Link, useSearchParams } from "react-router-dom"
import { useState } from "react"
import { cache, useRead, useWrite, type Page } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { keys, names, amount } from "../diary/model"
import { pack, type Pack } from "../prices/format"
import { Button, Empty, Loading } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { pageNumber, withPage } from "../ui/pageParams"
import { storeName } from "./catalog"
import "./nutritionQueue.css"

type Match = {
  id: number
  item_id: number
  name: string
  pack: Pack
  source_pack?: Pack
  source: string
  source_name: string
  source_url: string
  reason: string
  current: Record<string, number>
  proposed: Record<string, number>
  unit: "g" | "ml"
  source_unit: "g" | "ml"
  can_accept: boolean
}
const reasons: Record<string, string> = {
  generic_estimate: "Estimate for raw produce",
  similar_product: "Possible product match",
  different_pack: "Same name · different pack size",
  different_values: "Label values differ",
  previously_cleared: "Previously cleared",
  different_units: "Different label units",
}

function Compare({ match: m }: { match: Match }) {
  return (
    <table className="nutrition-compare">
      <caption className="sr">Nutrition label comparison</caption>
      <thead>
        <tr>
          <th scope="col">Nutrient</th>
          <th scope="col">
            Current
            <br />
            per 100 {m.unit}
          </th>
          <th scope="col">
            Source
            <br />
            per 100 {m.source_unit}
          </th>
        </tr>
      </thead>
      <tbody>
        {keys.map((k) => {
          const current = m.current[k + "_per_100" + m.unit]
          const proposed = m.proposed[k + "_per_100" + m.source_unit]
          const unit = k === "calories" ? "kcal" : "g"
          const fill = m.can_accept && current == null && proposed != null
          return (
            <tr key={k}>
              <th scope="row">{names[k]}</th>
              <td>{amount(current, unit)}</td>
              <td>
                {fill ? (
                  <strong>
                    <span className="sr">Add </span>
                    {amount(proposed, unit)}
                  </strong>
                ) : (
                  amount(proposed, unit)
                )}
              </td>
            </tr>
          )
        })}
      </tbody>
    </table>
  )
}

function Suggestion({
  match: m,
  done,
  reload,
}: {
  match: Match
  done: (message: string) => void
  reload: () => void
}) {
  const estimate = m.source === "composition"
  const review = useWrite<{ state: string }>("nutrition_matches/" + m.id, "PATCH", ({ state }) => {
    done(
      (state === "accepted"
        ? estimate
          ? "Saved estimate for "
          : "Filled missing values for "
        : "Dismissed suggestion for ") + m.name,
    )
  })
  const locked =
    review.isPending || review.isSuccess || review.error?.uncertain || review.error?.status === 409
  const source = m.source === "catalog" ? "Other catalog food" : storeName(m.source)
  return (
    <article className="card stack nutrition-suggestion">
      <div>
        <small>{reasons[m.reason] ?? "Check label"}</small>
        <h2>{displayName(m.name, m.pack)}</h2>
        <p>{pack(m.pack)}</p>
      </div>
      {estimate ? (
        <EstimateSource source={{ name: m.source_name, url: m.source_url }} />
      ) : (
        <div>
          <small>{source}</small>
          <br />
          <a target="_blank" rel="noreferrer" href={m.source_url}>
            {m.source_pack ? displayName(m.source_name, m.source_pack) : m.source_name}{" "}
            <ExternalLink size={15} aria-hidden="true" />
          </a>
          {m.source_pack && <p>Source pack · {pack(m.source_pack)}</p>}
        </div>
      )}
      <Compare match={m} />
      {estimate && m.can_accept ? (
        <p className="small">
          Only use this for plain, unbranded raw produce. People will see these values marked as
          estimated.
        </p>
      ) : m.can_accept ? (
        <p className="small">
          {m.source_pack
            ? "Check that the brand, flavour and ingredients match across both sizes."
            : "Check the flavour, pack and label."}{" "}
          Only missing values shown in bold will be added.
        </p>
      ) : (
        <p className="small">
          {m.unit !== m.source_unit ? "The labels use different units." : "This food has changed."}{" "}
          This suggestion cannot be applied.
        </p>
      )}
      {review.error?.status === 409 ? (
        <p role="alert">This suggestion has changed. Reload the queue before continuing.</p>
      ) : (
        <Failure error={review.error} />
      )}
      <div className="row wrap">
        {m.can_accept && (
          <Button
            icon={Check}
            disabled={locked}
            onClick={() => review.mutate({ decision: "accept" })}
          >
            {estimate ? "Use estimate" : "Fill missing values"}
          </Button>
        )}
        <Button
          icon={X}
          className="soft"
          disabled={locked}
          onClick={() => review.mutate({ decision: "dismiss" })}
        >
          Dismiss
        </Button>
        {review.error && (
          <Button
            className="plain"
            onClick={() => {
              review.reset()
              reload()
            }}
          >
            Reload queue
          </Button>
        )}
      </div>
    </article>
  )
}

export function NutritionQueue() {
  const [params, setParams] = useSearchParams()
  const page = pageNumber(params)
  const [notice, setNotice] = useState("")
  const { id } = useAccount()
  const result = useRead<{ matches: Match[]; pagination: Page }>(
    id,
    "nutrition_matches?per_page=5&page=" + page,
    true,
    0,
  )
  function select(n: number) {
    setNotice("")
    setParams(withPage(params, n))
    window.scrollTo(0, 0)
  }
  function done(message: string) {
    if (result.data?.matches.length === 1 && page > 1) select(page - 1)
    setNotice(message)
    void cache.invalidateQueries({ queryKey: [id] })
  }
  return (
    <div className="nutrition-queue narrow stack">
      <Link className="icon-link" to="/catalog">
        <ArrowLeft size={18} aria-hidden="true" />
        Catalog dashboard
      </Link>
      <h1>Review nutrition{result.data && " (" + result.data.pagination.total_entries + ")"}</h1>
      {notice && <p role="status">{notice}</p>}
      {result.error ? (
        <Failure error={result.error} retry={() => void result.refetch()} />
      ) : !result.data ? (
        <Loading />
      ) : (
        <>
          {!result.data.matches.length && (
            <Empty title={page === 1 ? "No suggestions to review" : "No suggestions on this page"}>
              Run a nutrition check from the catalog dashboard to look for missing values.
            </Empty>
          )}
          {result.data.matches.map((match) => (
            <Suggestion
              key={match.id}
              match={match}
              done={done}
              reload={() => void result.refetch()}
            />
          ))}
          <Pager page={result.data.pagination} select={select} />
        </>
      )}
    </div>
  )
}
