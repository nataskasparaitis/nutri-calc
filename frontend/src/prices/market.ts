import { useRead } from "../api/client"
import { useAccount } from "../auth/session"
import { createContext, useContext, type Dispatch, type SetStateAction } from "react"

export type Store = {
  id: number
  area: string
  retailer: string
  channel: string
  coverage: string
  source: string
  imports_available: boolean
}
export const label = (s: Store) =>
  [
    s.retailer + (s.source === "lastmile" ? " via LastMile" : ""),
    s.channel === "online" ? "online" : "in store",
    s.area,
  ]
    .filter(Boolean)
    .join(" · ")
export const programs: Record<string, string> = {
  lidl_plus: "Lidl Plus",
  rimi: "Mano Rimi",
  aciu: "Ačiū",
  iki: "IKI",
}
export const toggle = <T>(set: T[], value: T) =>
  set.includes(value) ? set.filter((x) => x !== value) : set.concat(value)
export type Choices = {
  area: string
  channel: string
  stores: number[]
  cards: string[]
  coupons: string
}
export const defaults: Choices = { area: "", channel: "", stores: [], cards: [], coupons: "" }
export type StoredChoices = Omit<Choices, "coupons">
type MarketState = {
  choice: Choices
  change: Dispatch<SetStateAction<Choices>>
  saved: StoredChoices | undefined
  remember: Dispatch<SetStateAction<StoredChoices | undefined>>
}
export const Market = createContext<MarketState | null>(null)
export function useMarket() {
  const market = useContext(Market)!
  const { choice } = market
  const source = useRead<{ stores: Store[] }>(useAccount().id, "stores")
  const all = source.data?.stores ?? []
  const { area, channel, cards, coupons, stores } = choice
  const matches = (s: Store) => (!area || s.area === area) && (!channel || s.channel === channel)
  const available = all.filter(matches)
  const includes = (s: Store) => matches(s) && (!stores.length || stores.includes(s.id))
  const selected = available.filter(includes)
  const eligibility = new URLSearchParams()
  if (cards.length) eligibility.set("cards", cards.join(","))
  const codes = coupons
    .split(",")
    .map((x) => x.trim())
    .filter(Boolean)
  if (codes.length) eligibility.set("coupons", codes.join(","))
  const terms = [...cards.map((c) => programs[c]), ...codes].join(", ") || "No card or coupon"
  return { ...market, source, available, all, selected, includes, terms, eligibility }
}
