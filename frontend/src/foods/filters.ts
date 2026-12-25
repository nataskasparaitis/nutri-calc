import { pageNumber, withPage } from "../ui/pageParams"
import { useCallback, useEffect, useState } from "react"
import { useLocation, useSearchParams } from "react-router-dom"

export const views = {
  all: "All foods",
  favorites: "Favorites",
  recent: "Recent",
  frequent: "Frequent",
}
export type View = keyof typeof views
type Filters = { text: string; page: number; view?: View }

export function foodFilters(params: URLSearchParams): Filters {
  const view = params.get("view")
  if (view === "favorites" || view === "recent" || view === "frequent")
    return { view, text: "", page: pageNumber(params) }
  return { text: params.get("search") ?? "", page: pageNumber(params) }
}

export function foodParams(current: URLSearchParams, { text, page, view }: Filters) {
  const params = withPage(current, page)
  if (view && view !== "all") params.set("view", view)
  else params.delete("view")
  if (text) params.set("search", text)
  else params.delete("search")
  return params
}

export function useFoodFilters(gallery: boolean) {
  const [params, setParams] = useSearchParams()
  const { key } = useLocation()
  // Keep the replacement dialog independent of the diary entry URL.
  const [local, setLocal] = useState<Filters>({ text: "", page: 1 })
  const filters = gallery ? foodFilters(params) : local
  // Input updates synchronously. Only settled searches should reach history and the API.
  const [draft, setDraft] = useState<{ text: string; key: string } | null>(null)
  if (draft && draft.key !== key) setDraft(null)

  const search = useCallback(
    (text: string) => {
      const next = { text, page: 1 }
      if (gallery) void setParams(foodParams(params, next), { replace: true })
      else {
        setDraft(null)
        setLocal(next)
      }
    },
    [gallery, params, setParams],
  )

  useEffect(() => {
    if (!draft) return
    const timer = window.setTimeout(() => search(draft.text), 150)
    return () => window.clearTimeout(timer)
  }, [draft, search])

  function select(page: number, view?: View) {
    setDraft(null)
    const next = view ? { view, text: "", page } : { ...filters, page }
    if (gallery) void setParams(foodParams(params, next))
    else setLocal(next)
  }
  return {
    ...filters,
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
