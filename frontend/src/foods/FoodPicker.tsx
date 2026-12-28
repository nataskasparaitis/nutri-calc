import { servingSizes } from "./servings"
import { CategoryFilter } from "../ui/CategoryFilter"
import { departments, foodCategories } from "./categories"
import { asMeal, diaryQuery } from "../diary/portion"
import { displayName, foodCount, foodSummary } from "./displayName"
import { Barcode } from "./Barcode"
import {
  FavoriteButton,
  DetailFavorite,
  FoodViews,
  useMemberships,
  type Favorite,
} from "./Favorites"
import { lazy, Suspense, useEffect, useRef } from "react"
import { ArrowLeft, Search, Plus, X, Ellipsis, Store, ChefHat, Tags } from "lucide-react"
import { Link, Navigate, useLocation, useNavigate, useParams } from "react-router-dom"
import { useAccount } from "../auth/session"
import { useQuery } from "@tanstack/react-query"
import { api, useRead, type ApiError, type Page } from "../api/client"
import { foodParams, useFoodFilters } from "./filters"
import { FoodPhoto } from "./FoodPhoto"
import { Failure } from "../api/Failure"
import { Log } from "../diary/Log"
import { mealName } from "../diary/model"
import { Button, Loading, Empty } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { type Food, perHundred, labelUnit } from "./food"
import { LabelValues } from "./Preview"
import { EstimateSource } from "./EstimateSource"
import "./foods.css"

const FoodEditor = lazy(() => import("./Manage").then((module) => ({ default: module.FoodEditor })))
const Manage = lazy(() => import("./Manage").then((module) => ({ default: module.Manage })))
function FoodName({ food, size }: { food: Food; size: "picker" | "catalog" }) {
  const summary = foodSummary(food)
  return (
    <span className={"food-name food-name-" + size}>
      <FoodPhoto source={food.image_url} size={size} />
      <span>
        <strong>{displayName(food.name, food)}</strong>
        {summary && <small>{summary}</small>}
      </span>
    </span>
  )
}
type Results = ({ items: Food[] } | { favorite_items: Favorite[] }) & {
  pagination: Page
  has_other_foods: boolean
  available_categories?: string[]
}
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
  const { search } = useLocation()
  const { text, page, change, submit, select, waiting, view, category, chooseCategory } =
    useFoodFilters(gallery)
  const source =
    view === "all"
      ? "items"
      : "users/" + user.id + "/" + (view === "favorites" ? "favorite_items" : "items/" + view)
  const path =
    source +
    "?" +
    new URLSearchParams({
      ...(view === "all" && { search: text }),
      ...(category && { category }),
      page: String(page),
      per_page: "20",
    })
  const results = useQuery<Results, ApiError>({
    queryKey: [user.id, path],
    queryFn: ({ signal }) => api<Results>(path, { signal }),
    enabled: active && !waiting,
    // Returning to this tab shouldn't move a heart out from under the user.
    refetchOnWindowFocus: view === "favorites",
    refetchOnReconnect: view === "favorites",
  })
  const favorites =
    results.data && "favorite_items" in results.data ? results.data.favorite_items : undefined
  const items =
    results.data && "items" in results.data
      ? results.data.items
      : (favorites?.map((f) => f.item) ?? [])
  const check = useMemberships(items, active && !waiting && !favorites)
  const matches = favorites
    ? Object.fromEntries(favorites.map((f) => [f.item.id, f.id]))
    : check.data?.memberships
  const selected = useRef<HTMLButtonElement | null>(null)
  useEffect(() => {
    if (active && selected.current) selected.current.focus()
  }, [active])
  const available = results.data?.available_categories
  // A removed favorite or a retired food can invalidate a saved filter.
  if (
    gallery &&
    active &&
    !waiting &&
    !results.isFetching &&
    category &&
    available &&
    !available.includes(category)
  ) {
    const next = foodParams(new URLSearchParams(search), { view, text, page: 1 })
    return <Navigate to={{ search: next.toString() }} replace />
  }
  return (
    <div hidden={!active}>
      <div className="food-query">
        <div className="search">
          <Search size={20} />
          <input
            aria-label="Search foods"
            type="text"
            placeholder={view === "all" ? "Food or barcode" : "Search all foods"}
            enterKeyHint="search"
            onKeyDown={(e) => {
              if (e.key === "Enter" && !e.nativeEvent.isComposing) {
                e.preventDefault()
                submit()
              }
            }}
            value={text}
            onChange={(e) => change(e.target.value)}
          />
          {text && (
            <Button aria-label="Clear search" className="plain" onClick={() => change("")}>
              <X size={20} />
            </Button>
          )}
        </div>
        {gallery && <Barcode text={text} />}
      </div>
      <div className="collections row spread wrap">
        <FoodViews view={view} choose={(next) => select(1, next)} />
        {gallery && (
          <div className="row wrap catalog-shortcuts">
            <Link className="btn plain" to={"/recipes" + diaryQuery(search, true)}>
              <ChefHat aria-hidden="true" size={18} />
              Log a recipe
            </Link>
            <Link className="btn plain" to={"/prices" + diaryQuery(search)}>
              <Store aria-hidden="true" size={18} />
              Stores &amp; offers
            </Link>
          </div>
        )}
      </div>
      <div className={gallery ? "category-layout" : undefined}>
        {gallery && (
          <CategoryFilter
            categories={results.data?.has_other_foods ? foodCategories : departments}
            available={view === "all" ? undefined : (available ?? [])}
            value={category}
            choose={chooseCategory}
          />
        )}
        <div>
          {waiting || results.isPending ? (
            <Loading>Finding foods…</Loading>
          ) : results.error ? (
            <Failure error={results.error} retry={results.refetch} />
          ) : (
            <>
              <p role="status" className="small muted">
                {foodCount(results.data.pagination.total_entries)}
              </p>
              {check.error && !favorites && (
                <Button className="plain" onClick={() => void check.refetch()}>
                  Retry favorite status
                </Button>
              )}
              {items.length === 0 && (
                <Empty
                  title={
                    page > 1
                      ? "No foods on this page"
                      : category
                        ? "No foods in this category"
                        : view === "all"
                          ? "No foods found"
                          : view === "favorites"
                            ? "No favorites yet"
                            : "No foods logged yet"
                  }
                >
                  {category && (
                    <Button className="soft" onClick={() => chooseCategory("")}>
                      Show everything
                    </Button>
                  )}
                  {page === 1 && !category && (
                    <p>
                      {view === "all"
                        ? "Try a different name or barcode."
                        : view === "favorites"
                          ? "Tap the heart on a food to save it here."
                          : "Foods you log will appear here."}
                    </p>
                  )}
                  {!category && view !== "all" && (
                    <Button className="soft" onClick={() => select(1, "all")}>
                      Search all foods
                    </Button>
                  )}
                </Empty>
              )}
              <div className={gallery ? "food-grid" : undefined}>
                {items.map((food) => (
                  <div className={gallery ? "food-card" : "food-option"} key={food.id}>
                    <button
                      type="button"
                      className={gallery ? "food-row food-tile" : "food-row row spread"}
                      onClick={(e) => {
                        selected.current = e.currentTarget
                        choose(food.id, food)
                      }}
                    >
                      <FoodName food={food} size={gallery ? "catalog" : "picker"} />
                    </button>
                    <FavoriteButton food={food} matches={matches} />
                  </div>
                ))}
              </div>
              <Pager
                page={results.data.pagination}
                select={(n) => {
                  select(n)
                  window.scrollTo(0, 0)
                }}
              />
            </>
          )}
        </div>
      </div>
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
  const canManage = user.admin === true
  if (action && !canManage) return <Empty title="Only admins can manage this food" />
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
              {servingSizes(food)
                .map((s) => "1 " + s.name + " · " + s.grams + " g")
                .join("  /  ")}
            </small>
          )}
        </div>
        <DetailFavorite food={food} />
        {managing && (
          <Button icon={Plus} className="plain" onClick={() => go("/" + id)}>
            Log food
          </Button>
        )}
      </div>
      {food.nutrition_estimate && <EstimateSource source={food.nutrition_estimate} />}
      {managing ? (
        <>
          <h2>Per 100 {labelUnit(food)}</h2>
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
  const meal = asMeal(new URLSearchParams(search).get("meal"))
  const part = useParams()["*"] ?? ""
  function go(value: string) {
    void navigate("/foods" + value + search)
  }
  return (
    <div className={part ? "narrow stack food-screen" : "stack catalog"}>
      {part ? (
        <div className="row wrap spread portion-actions">
          <Button className="plain" onClick={() => go("")}>
            <ArrowLeft size={18} />
            Back to foods
          </Button>
          {/^\d+$/.test(part) && (
            <div className="row">
              <Link className="btn plain" to={"/prices/" + part + search}>
                <Tags aria-hidden="true" size={18} />
                Prices
              </Link>
              {user.admin && (
                <Button
                  className="plain"
                  title="Manage food"
                  aria-label="Manage"
                  onClick={() => go("/" + part + "/manage")}
                >
                  <Ellipsis size={22} />
                </Button>
              )}
            </div>
          )}
        </div>
      ) : (
        <div className="row wrap spread catalog-actions">
          <h1>{meal ? "Add to " + mealName(meal) : "Foods"}</h1>
          {user.admin && (
            <Button icon={Plus} className="soft create-food" onClick={() => go("/new")}>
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
