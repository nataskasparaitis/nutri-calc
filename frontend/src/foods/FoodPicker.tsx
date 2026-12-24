import { canEdit } from "./attributes"
import { lazy, Suspense, useEffect, useRef, useState, type ReactNode } from "react"
import { ArrowLeft, ChevronRight, Search, Plus, X } from "lucide-react"
import { useLocation, useNavigate, useParams } from "react-router-dom"
import { useAccount } from "../auth/session"
import { cache, useRead, type Page } from "../api/client"
import { FoodPhoto } from "./FoodPhoto"
import { Failure } from "../api/Failure"
import { amount } from "../diary/model"
import { Button, Field, Loading, Empty } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { type Food, positive, perHundred } from "./food"
import { Preview, LabelValues, useDebounce } from "./Preview"
import "./foods.css"

const FoodEditor = lazy(() => import("./Manage").then((module) => ({ default: module.FoodEditor })))
const Manage = lazy(() => import("./Manage").then((module) => ({ default: module.Manage })))
function FoodName({ food, size }: { food: Food; size: "picker" | "catalog" | "detail" }) {
  return (
    <span className={"food-name food-name-" + size}>
      <FoodPhoto source={food.image_url} size={size} />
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
  gallery = false,
}: {
  choose: (id: number, food: Food) => void
  active: boolean
  gallery?: boolean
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
          <div className={gallery ? "food-grid" : undefined}>
            {results.data.items.map((food) => (
              <button
                type="button"
                className={gallery ? "food-row food-tile" : "food-row row spread"}
                key={food.id}
                onClick={(e) => {
                  selected.current = e.currentTarget
                  choose(food.id, food)
                }}
              >
                <FoodName food={food} size={gallery ? "catalog" : "picker"} />
                {!gallery && <ChevronRight size={19} />}
              </button>
            ))}
          </div>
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
      <FoodName food={food} size={children ? "picker" : "detail"} />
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
  const catalog = base === "/foods"
  const gallery = catalog && !part
  const canCreate = user.admin === true
  function go(value: string) {
    void navigate(base + value + search)
  }
  return (
    <div className={gallery ? "stack catalog" : "narrow stack"}>
      <div className="row wrap spread">
        <h1>{catalog ? "Foods" : "Log food"}</h1>
        {!part && canCreate && (
          <Button className="soft" onClick={() => go("/new")}>
            <Plus size={19} />
            Create food
          </Button>
        )}
      </div>
      <section className={gallery ? "stack" : "stack card"}>
        <Suspense fallback={<Loading />}>
          <SearchList active={!part} gallery={catalog} choose={(id) => go("/" + id)} />
          {part && (
            <>
              <div>
                <Button className="plain" onClick={() => go("")}>
                  <ArrowLeft size={18} />
                  Back to foods
                </Button>
              </div>
              {part === "new" ? (
                canCreate ? (
                  <FoodEditor go={go} />
                ) : (
                  <Empty title="Only admins can create foods" />
                )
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
