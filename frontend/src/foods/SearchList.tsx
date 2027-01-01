import { useContext, useEffect, useRef } from "react"
import { Link, Navigate, useLocation, type SetURLSearchParams } from "react-router-dom"
import { useQuery } from "@tanstack/react-query"
import { Search, X, Store, ChefHat } from "lucide-react"
import { Account } from "../auth/session"
import { api, type ApiError, type Page } from "../api/client"
import { Failure } from "../api/Failure"
import { diaryQuery } from "../diary/portion"
import { CategoryFilter } from "../ui/CategoryFilter"
import { Button, Loading, Empty } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { departments, foodCategories } from "./categories"
import { displayName, foodCount, foodSummary } from "./displayName"
import { Barcode } from "./Barcode"
import { FavoriteButton, FoodViews, useMemberships, type Favorite } from "./Favorites"
import { foodParams, useFoodFilters, type Filters, type View } from "./filters"
import { FoodPhoto } from "./FoodPhoto"
import type { Food } from "./food"
import "./foods.css"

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
function emptyTitle(page: number, view: View, text: string, category?: string) {
  if (page > 1) return "No foods on this page"
  if (text) return view === "favorites" ? "No matching favorites" : "No matching foods"
  if (category) return "No foods in this category"
  if (view === "all") return "No foods found"
  return view === "favorites" ? "No favorites yet" : "No foods logged yet"
}

type Results = ({ items: Food[] } | { favorite_items: Favorite[] }) & {
  pagination: Page
  has_other_foods: boolean
  available_categories?: string[]
  available_restaurants?: string[]
}
export function SearchList({
  choose,
  active,
  setGalleryParams,
  initial,
  included,
}: {
  initial?: Filters
  included?: ReadonlySet<number>
  choose: (id: number, food: Food, filters: Filters) => void
  active: boolean
  setGalleryParams?: SetURLSearchParams
}) {
  const user = useContext(Account)
  const gallery = !!setGalleryParams
  const account = user?.id ?? 0
  const { search } = useLocation()
  const {
    text,
    page,
    change,
    submit,
    select,
    recoverPage,
    waiting,
    view,
    category,
    restaurant,
    chooseCategory,
  } = useFoodFilters(setGalleryParams, !!user, initial)
  const source =
    view === "all"
      ? "items"
      : "users/" + account + "/" + (view === "favorites" ? "favorite_items" : "items/" + view)
  const path =
    source +
    "?" +
    new URLSearchParams({
      ...((view === "all" || text) && { search: text }),
      ...(category && { category }),
      ...(restaurant && { restaurant }),
      ...(!gallery && { groceries_only: "true" }),
      page: String(page),
      per_page: "20",
    })
  const results = useQuery<Results, ApiError>({
    queryKey: [account, path],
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
  const searchField = useRef<HTMLInputElement>(null)
  const selected = useRef<HTMLButtonElement | null>(null)
  useEffect(() => {
    if (active && selected.current) selected.current.focus()
  }, [active])
  // Only a successful removal in this list can trigger a page correction.
  // Wait for the server totals so simultaneous edits and filtered lists work too.
  const removal = useRef<{ path: string; previous?: Results } | null>(null)
  useEffect(() => {
    const pending = removal.current
    if (!pending) return
    if (!active || waiting || path !== pending.path || results.error) {
      removal.current = null
      return
    }
    if (!results.data || results.isFetching || results.data === pending.previous) return
    removal.current = null
    const last = Math.max(1, results.data.pagination.total_pages)
    if (page > last && !favorites?.length) recoverPage(last)
  }, [
    active,
    waiting,
    path,
    page,
    results.data,
    results.error,
    results.isFetching,
    favorites,
    recoverPage,
  ])
  const available = results.data?.available_categories
  const restaurants = results.data?.available_restaurants
  if (
    gallery &&
    active &&
    !waiting &&
    !results.isFetching &&
    restaurant &&
    restaurants &&
    !restaurants.includes(restaurant)
  ) {
    const next = foodParams(new URLSearchParams(search), { view, text, page: 1, category })
    return <Navigate to={{ search: next.toString() }} replace />
  }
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
            ref={searchField}
            aria-label="Search foods"
            type="text"
            aria-description={view === "all" ? undefined : "Searching " + view + " only"}
            placeholder={
              view === "all"
                ? "Food or barcode"
                : "Search " + view + (view === "favorites" ? "" : " foods")
            }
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
        {gallery && user && <Barcode text={text} />}
      </div>
      {user && (
        <div className="collections row spread wrap">
          <FoodViews view={view} choose={(next) => select(1, next)} />
          {gallery && (
            <div className="row wrap catalog-shortcuts">
              <Link className="btn plain" to={"/recipes" + diaryQuery(search, true)}>
                <ChefHat aria-hidden="true" size={18} />
                Log a recipe
              </Link>
              <Link
                className="btn plain"
                to={"/prices" + diaryQuery(search)}
                state={{ owner: user.id, gallery: search }}
              >
                <Store aria-hidden="true" size={18} />
                Stores &amp; offers
              </Link>
            </div>
          )}
        </div>
      )}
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
          {gallery && category === "restaurants" && !!restaurants?.length && (
            <div role="group" aria-label="Restaurant" className="row wrap restaurant-filter">
              {["", ...restaurants].map((name) => (
                <Button
                  key={name}
                  type="button"
                  className={(restaurant ?? "") === name ? "" : "soft"}
                  aria-pressed={(restaurant ?? "") === name}
                  onClick={() => chooseCategory("restaurants", name)}
                >
                  {name || "All restaurants"}
                </Button>
              ))}
            </div>
          )}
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
                <Empty title={emptyTitle(page, view, text, category)}>
                  {category && (
                    <Button className="soft" onClick={() => chooseCategory("")}>
                      Show everything
                    </Button>
                  )}
                  {page === 1 && !category && (!text || view === "all") && (
                    <p>
                      {view === "all"
                        ? "Try a different name or barcode."
                        : view === "favorites"
                          ? "Tap the heart on a food to save it here."
                          : "Foods you log will appear here."}
                    </p>
                  )}
                  {view !== "all" && (
                    <Button className="soft" onClick={() => select(1, "all", true)}>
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
                      disabled={included?.has(food.id)}
                      onClick={(e) => {
                        selected.current = e.currentTarget
                        choose(food.id, food, { text, view, page, category, restaurant })
                      }}
                    >
                      <FoodName food={food} size={gallery ? "catalog" : "picker"} />
                      {included?.has(food.id) && <small>Already in this batch</small>}
                    </button>
                    {user && (
                      <FavoriteButton
                        food={food}
                        matches={matches}
                        onRemoved={
                          favorites && page > 1
                            ? () => {
                                removal.current = { path, previous: results.data }
                              }
                            : undefined
                        }
                      />
                    )}
                  </div>
                ))}
              </div>
              <Pager
                page={results.data.pagination}
                select={(n) => {
                  select(n)
                  if (gallery) window.scrollTo(0, 0)
                  else searchField.current?.closest("dialog")?.scrollTo(0, 0)
                }}
              />
            </>
          )}
        </div>
      </div>
    </div>
  )
}
