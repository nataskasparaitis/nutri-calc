import { lazy, Suspense } from "react"
import { canEdit } from "./attributes"
import { useEffect, useRef, useState, type ReactNode } from "react"
import { ArrowLeft, ChevronRight, Search, Carrot, X } from "lucide-react"
import { useLocation, useNavigate, useParams } from "react-router-dom"
import { useAccount } from "../auth/session"
import { cache, useRead, type Page } from "../api/client"
import { externalImage } from "../api/external"
import { Failure } from "../api/Failure"
import { amount } from "../diary/model"
import { Button, Field, Loading, Empty } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { type Food, positive, perHundred } from "./food"
import { Preview, LabelValues, useDebounce } from "./Preview"
import "./foods.css"

const FoodEditor = lazy(() => import("./Manage").then((module) => ({ default: module.FoodEditor })))
const Manage = lazy(() => import("./Manage").then((module) => ({ default: module.Manage })))
function Picture({ food }: { food: Food }) {
  const [failed, setFailed] = useState("")
  const url = externalImage(food.image_url)
  return url && failed !== url ? (
    <img
      className="photo"
      src={url}
      alt=""
      width="56"
      height="56"
      loading="lazy"
      referrerPolicy="no-referrer"
      onError={() => setFailed(url)}
    />
  ) : (
    <span className="photo">
      <Carrot size={26} />
    </span>
  )
}
function FoodName({ food }: { food: Food }) {
  return (
    <span className="row food-name">
      <Picture food={food} />
      <span>
        <strong>{food.name}</strong>
        <br />
        <small>
          {amount(food.calories_per_100g, "kcal")} per 100 g
          {food.serving_name && " · " + food.serving_name + " (" + food.serving_grams + " g)"}
        </small>
      </span>
    </span>
  )
}
type Results = { items: Food[]; pagination: Page }
export function SearchList({
  choose,
  active,
}: {
  choose: (id: number, food: Food) => void
  active: boolean
}) {
  const user = useAccount()
  const [text, setText] = useState("")
  const [page, setPage] = useState(1)
  const query = useDebounce(text)
  const waiting = query !== text
  const results = useRead<Results>(
    user.id,
    "items?" + new URLSearchParams({ search: query, page: String(page), per_page: "20" }),
    active && !waiting,
  )
  function change(value: string) {
    setText(value)
    setPage(1)
  }
  const selected = useRef<HTMLButtonElement | null>(null)
  useEffect(() => {
    if (active && selected.current) selected.current.focus()
  }, [active])
  return (
    <div hidden={!active}>
      <div className="search">
        <Search size={20} />
        <input
          aria-label="Search foods"
          type="text"
          placeholder="Search foods or enter a barcode"
          value={text}
          onChange={(e) => change(e.target.value)}
        />
        {text && (
          <Button aria-label="Clear search" className="plain" onClick={() => change("")}>
            <X size={20} />
          </Button>
        )}
      </div>
      {waiting || results.isPending ? (
        <Loading>Finding foods…</Loading>
      ) : results.error ? (
        <Failure error={results.error} retry={results.refetch} />
      ) : (
        <>
          <p role="status" className="small muted">
            {results.data.pagination.total_entries} foods
          </p>
          {results.data.items.length === 0 && (
            <Empty title="No foods found">
              <p>Try a different name or barcode.</p>
            </Empty>
          )}
          {results.data.items.map((food) => (
            <button
              type="button"
              className="food-row row spread"
              key={food.id}
              onClick={(e) => {
                selected.current = e.currentTarget
                choose(food.id, food)
              }}
            >
              <FoodName food={food} />
              <ChevronRight size={19} />
            </button>
          ))}
          <Pager
            page={results.data.pagination}
            select={(n) => {
              setPage(n)
              window.scrollTo(0, 0)
            }}
          />
        </>
      )}
    </div>
  )
}
function Detail({
  id,
  edit,
  go,
  children,
}: {
  id: number
  edit: boolean
  go: (path: string) => void
  children?: (food: Food) => ReactNode
}) {
  const user = useAccount()
  const navigate = useNavigate()
  const { search } = useLocation()
  function goToLog() {
    const value = positive(grams)
    if (!value) return
    cache.setQueryData([user.id, "portion", id], String(value))
    void navigate("/add/" + id + search)
  }
  const result = useRead<{ item: Food }>(user.id, "items/" + id)
  const [grams, setGrams] = useState("100")
  if (result.error) return <Failure error={result.error} retry={result.refetch} />
  if (!result.data) return <Loading />
  const food = result.data.item
  const owner = canEdit(food, user.id)
  if (edit)
    return owner ? (
      <FoodEditor food={food} go={go} />
    ) : (
      <Empty title="Only the creator can edit this food" />
    )
  return (
    <div className="stack">
      <FoodName food={food} />
      {owner && !children && <Manage food={food} go={go} />}
      {!children && (
        <>
          <h2>Per 100 g</h2>
          <LabelValues values={perHundred(food)} />
        </>
      )}
      {children ? (
        children(food)
      ) : (
        <>
          <Field
            label="Portion (g)"
            value={grams}
            inputMode="decimal"
            onChange={(e) => setGrams(e.target.value)}
          />
          <Preview food={food} grams={positive(grams)} />
          <Button disabled={!positive(grams)} onClick={goToLog}>
            Log this food
          </Button>
        </>
      )}
    </div>
  )
}

export function FoodPicker({ render }: { render?: (food: Food) => ReactNode }) {
  const user = useAccount()
  const navigate = useNavigate()
  const { pathname, search } = useLocation()
  const part = useParams()["*"] ?? ""
  const base = pathname.slice(0, pathname.length - part.length).replace(/\/$/, "")
  function go(value: string) {
    void navigate(base + value + search)
  }
  return (
    <div className="narrow stack">
      <h1>{base === "/foods" ? "Foods" : "Add food"}</h1>
      <section className="stack card">
        <Suspense fallback={<Loading />}>
          {!part && user.admin && (
            <div>
              <Button className="soft" onClick={() => go("/new")}>
                Create food
              </Button>
            </div>
          )}
          <SearchList active={!part} choose={(id) => go("/" + id)} />
          {part && (
            <>
              <div>
                <Button className="plain" onClick={() => go("")}>
                  <ArrowLeft size={18} />
                  Back to foods
                </Button>
              </div>
              {part === "new" && user.admin ? (
                <FoodEditor go={go} />
              ) : /^[1-9]\d*(\/edit)?$/.test(part) ? (
                <Detail
                  key={part}
                  go={go}
                  edit={part.endsWith("/edit")}
                  id={Number(part.split("/")[0])}
                >
                  {render}
                </Detail>
              ) : (
                <Empty title="Food not found" />
              )}
            </>
          )}
        </Suspense>
      </section>
    </div>
  )
}
