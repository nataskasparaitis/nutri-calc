import { categoryFrom } from "../ui/CategoryFilter"
import { foodCategories } from "./categories"
import { pageNumber, withPage } from "../ui/pageParams"
import { useCallback, useEffect, useState } from "react"
import { useLocation, useSearchParams, type SetURLSearchParams } from "react-router-dom"

export const views = {
  all: "All foods",
  favorites: "Favorites",
  recent: "Recent",
  frequent: "Frequent",
}
export type View = keyof typeof views
export type Filters = {
  text: string
  page: number
  view?: View
  category?: string
  restaurant?: string
}

export function foodFilters(params: URLSearchParams, personal = true): Filters {
  const view = personal && params.get("view")
  const category = categoryFrom(params, foodCategories)
  const restaurant = category === "restaurants" ? params.get("restaurant") : null
  const list = view === "favorites" || view === "recent" || view === "frequent" ? view : undefined
  return {
    category,
    ...(restaurant && { restaurant }),
    view: list,
    text: params.get("search") ?? "",
    page: pageNumber(params),
  }
}

export function foodParams(
  current: URLSearchParams,
  { text, page, view, category, restaurant }: Filters,
) {
  const params = withPage(current, page)
  if (view && view !== "all") params.set("view", view)
  else params.delete("view")
  if (category) params.set("category", category)
  else params.delete("category")
  if (category === "restaurants" && restaurant) params.set("restaurant", restaurant)
  else params.delete("restaurant")
  if (text) params.set("search", text)
  else params.delete("search")
  return params
}

export function useFoodFilters(
  setParams: SetURLSearchParams | undefined,
  personal: boolean,
  initial?: Filters,
) {
  const [params] = useSearchParams()
  const { key } = useLocation()
  // Embedded pickers must not change the filters of the page behind them.
  const [local, setLocal] = useState<Filters>(initial ?? { text: "", page: 1 })
  const filters = setParams ? foodFilters(params, personal) : local
  // Input updates synchronously. Only settled searches should reach history and the API.
  const [draft, setDraft] = useState<{ text: string; key: string } | null>(null)
  if (draft && draft.key !== key) setDraft(null)

  // A deferred navigation would reset the first keystroke typed just after
  // switching lists. Commit each explicit list change before accepting more input.
  const search = useCallback(
    (text: string) => {
      const next = {
        text,
        page: 1,
        view: filters.view,
        category: filters.category,
        restaurant: filters.restaurant,
      }
      if (setParams) void setParams(foodParams(params, next), { replace: true, flushSync: true })
      else {
        setDraft(null)
        setLocal(next)
      }
    },
    [params, setParams, filters.category, filters.restaurant, filters.view],
  )

  useEffect(() => {
    if (!draft) return
    const timer = window.setTimeout(() => search(draft.text), 150)
    return () => window.clearTimeout(timer)
  }, [draft, search])

  function select(page: number, view?: View, keepText = false) {
    setDraft(null)
    const next = view ? { view, text: keepText ? filters.text : "", page } : { ...filters, page }
    if (setParams) void setParams(foodParams(params, next), { flushSync: true })
    else setLocal(next)
  }
  return {
    ...filters,
    recoverPage: (page: number) => {
      if (setParams) void setParams(foodParams(params, { ...filters, page }), { replace: true })
      else setLocal({ ...filters, page })
    },
    chooseCategory: (category: string, restaurant?: string) => {
      setDraft(null)
      void setParams?.(
        foodParams(params, {
          ...filters,
          text: draft?.text ?? filters.text,
          category,
          restaurant,
          page: 1,
        }),
        { flushSync: true },
      )
    },
    view: filters.view ?? "all",
    text: draft?.text ?? filters.text,
    waiting: !!draft,
    change: (text: string) => (text ? setDraft({ text, key }) : search("")),
    submit: () => {
      if (draft) search(draft.text)
    },
    select,
  }
}
