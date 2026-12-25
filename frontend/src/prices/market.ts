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
export const Market = createContext<[Choices, Dispatch<SetStateAction<Choices>>] | null>(null)
export function useMarket() {
  const [choice, change] = useContext(Market)!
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
  return { choice, change, source, available, all, selected, includes, terms, eligibility }
}
