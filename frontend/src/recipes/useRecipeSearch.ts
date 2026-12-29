import { useCallback, useEffect, useState } from "react"
import { useLocation, useSearchParams, type SetURLSearchParams } from "react-router-dom"
import { withPage } from "../ui/pageParams"

export type RecipeSearchProps = { setGalleryParams: SetURLSearchParams }
export type RecipeQuery = ReturnType<typeof useRecipeSearch>

export function useRecipeSearch(update: SetURLSearchParams) {
  const [params] = useSearchParams()
  const { key } = useLocation()
  const [draft, setDraft] = useState<{ key: string; text: string } | null>(null)
  // Browser history and collection changes supersede unfinished searches.
  if (draft && draft.key !== key) setDraft(null)

  const apply = useCallback(
    (text: string) => {
      const next = withPage(params, 1)
      // Keep trailing spaces while typing a second word. The API query is trimmed.
      if (text.trim()) next.set("search", text)
      else next.delete("search")
      void update(next, { replace: true, flushSync: true })
    },
    [params, update],
  )

  useEffect(() => {
    if (!draft) return
    const timer = window.setTimeout(() => apply(draft.text), 150)
    return () => window.clearTimeout(timer)
  }, [apply, draft])

  return {
    text: draft?.text ?? params.get("search") ?? "",
    waiting: !!draft,
    change: (text: string) => (text ? setDraft({ key, text }) : apply("")),
    submit: () => {
      if (draft) apply(draft.text)
    },
    applyFilters: (next: URLSearchParams) => void update(next, { flushSync: true }),
  }
}
