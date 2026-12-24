import { useEffect, useState } from "react"
import { useLocation, useSearchParams } from "react-router-dom"

type Filters = { text: string; page: number }

export function foodFilters(params: URLSearchParams): Filters {
  const raw = params.get("page") ?? ""
  const page = /^[1-9]\d*$/.test(raw) && Number.isSafeInteger(Number(raw)) ? Number(raw) : 1
  return { text: params.get("search") ?? "", page }
}

export function foodParams(current: URLSearchParams, { text, page }: Filters) {
  const params = new URLSearchParams(current)
  if (text) params.set("search", text)
  else params.delete("search")
  if (page > 1) params.set("page", String(page))
  else params.delete("page")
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

  useEffect(() => {
    if (!draft) return
    const timer = window.setTimeout(() => {
      const next = { text: draft.text, page: 1 }
      if (gallery) void setParams(foodParams(params, next), { replace: true })
      else {
        setLocal(next)
        setDraft(null)
      }
    }, 250)
    return () => window.clearTimeout(timer)
  }, [draft, gallery, params, setParams])

  function select(page: number) {
    const next = { ...filters, page }
    if (gallery) void setParams(foodParams(params, next))
    else setLocal(next)
  }
  return {
    ...filters,
    text: draft?.text ?? filters.text,
    waiting: !!draft,
    change: (text: string) => setDraft({ text, key }),
    select,
  }
}
