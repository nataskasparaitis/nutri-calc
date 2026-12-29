import { useContext } from "react"
import { useLocation } from "react-router-dom"
import { Account } from "../auth/session"
import type { Filters } from "./filters"

export type RecipeOrigin = {
  kind: "recipe"
  id: number
  page: number
  search: string
  picker?: Filters
  multiplePages?: boolean
}

type Origin =
  | RecipeOrigin
  | { kind: "diary"; search: string }
  | { kind: "shared"; id: number; search: string; popular: boolean }

// Never put a private return destination or picker state in a shareable food URL.
export function useFoodOrigin(): Origin | undefined {
  const { state } = useLocation()
  const user = useContext(Account)
  if (user?.id !== state?.owner) return
  const origin = state?.origin as Origin | undefined
  if (
    !origin ||
    typeof origin.search !== "string" ||
    (origin.search && !origin.search.startsWith("?"))
  )
    return
  if (origin.kind === "shared" && Number.isSafeInteger(origin.id) && origin.id > 0) return origin
  if (!user) return
  if (
    origin.kind === "diary" ||
    (origin.kind === "recipe" && Number.isSafeInteger(origin.id) && origin.id > 0)
  )
    return origin
}

export function recipeReturn(origin: RecipeOrigin) {
  return "/recipes/" + origin.id + origin.search
}

export function returnFromFood(origin: Origin | undefined, owner?: number) {
  switch (origin?.kind) {
    case "diary":
      return { label: "Back to diary", path: "/" + origin.search }
    case "shared":
      return {
        label: "Back to recipe",
        path: "/public/recipes/" + origin.id + origin.search,
        state: { popular: origin.popular },
      }
    case "recipe":
      return {
        label: origin.picker ? "Back to ingredients" : "Back to recipe",
        path: recipeReturn(origin),
        state: { owner, page: origin.page, picker: origin.picker },
      }
  }
}
