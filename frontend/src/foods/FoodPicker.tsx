import { canEdit } from "./attributes"
import { lazy, Suspense, useEffect, useRef, useState } from "react"
import { ArrowLeft, ChevronRight, Search, Plus, X } from "lucide-react"
import { useLocation, useNavigate, useParams } from "react-router-dom"
import { useAccount } from "../auth/session"
import { useRead, type Page } from "../api/client"
import { FoodPhoto } from "./FoodPhoto"
import { Failure } from "../api/Failure"
import { Log } from "../diary/Log"
import { amount } from "../diary/model"
import { Button, Loading, Empty } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { type Food, perHundred } from "./food"
import { LabelValues, useDebounce } from "./Preview"
import "./foods.css"

const FoodEditor = lazy(() => import("./Manage").then((module) => ({ default: module.FoodEditor })))
const Manage = lazy(() => import("./Manage").then((module) => ({ default: module.Manage })))
function FoodName({ food, size }: { food: Food; size: "picker" | "catalog" }) {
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
          placeholder="Food name or barcode"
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
type Go = (path: string) => void

function SelectedFood({ id, action, go }: { id: number; action?: string; go: Go }) {
  const user = useAccount()
  const result = useRead<{ item: Food }>(user.id, "items/" + id)
  if (result.error) return <Failure error={result.error} retry={result.refetch} />
  if (!result.data) return <Loading />
  const food = result.data.item
  const owner = canEdit(food, user.id)
  if (action && !owner) return <Empty title="Only the creator can manage this food" />
  if (action === "edit") return <FoodEditor food={food} go={go} />
  const managing = action === "manage"
  return (
    <div className="card stack selected-food">
      <div className="row spread">
        <FoodPhoto source={food.image_url} size="picker" />
        <div className="selected-name">
          <h1>{food.name}</h1>
          {food.serving_name && (
            <small>
              1 {food.serving_name} · {food.serving_grams} g
            </small>
          )}
        </div>
        {owner && (
          <Button className="plain" onClick={() => go("/" + id + (managing ? "" : "/manage"))}>
            {managing ? "Log food" : "Manage"}
          </Button>
        )}
      </div>
      {managing ? (
        <>
          <h2>Per 100 g</h2>
          <LabelValues values={perHundred(food)} />
          <Manage food={food} go={go} />
        </>
      ) : (
        <Log food={food} />
      )}
    </div>
  )
}

function FoodScreen({ part, go }: { part: string; go: Go }) {
  const user = useAccount()
  if (part === "new")
    return user.admin === true ? (
      <FoodEditor go={go} />
    ) : (
      <Empty title="Only admins can create foods" />
    )
  const match = /^([1-9]\d*)(?:\/(manage|edit))?$/.exec(part)
  if (!match || !Number.isSafeInteger(Number(match[1]))) return <Empty title="Food not found" />
  return <SelectedFood key={part} id={Number(match[1])} action={match[2]} go={go} />
}

export function FoodPicker() {
  const user = useAccount()
  const navigate = useNavigate()
  const { search } = useLocation()
  const part = useParams()["*"] ?? ""
  function go(value: string) {
    void navigate("/foods" + value + search)
  }
  return (
    <div className={part ? "narrow stack food-screen" : "stack catalog"}>
      {part ? (
        <div>
          <Button className="plain" onClick={() => go("")}>
            <ArrowLeft size={18} />
            Back to foods
          </Button>
        </div>
      ) : (
        <div className="row wrap spread">
          <h1>Foods</h1>
          {user.admin === true && (
            <Button className="soft" onClick={() => go("/new")}>
              <Plus size={19} />
              Create food
            </Button>
          )}
        </div>
      )}
      <SearchList active={!part} gallery choose={(id) => go("/" + id)} />
      {part && (
        <Suspense fallback={<Loading />}>
          <FoodScreen part={part} go={go} />
        </Suspense>
      )}
    </div>
  )
}
