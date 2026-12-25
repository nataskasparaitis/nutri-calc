import { isDay, localDay, shift } from "../diary/date"

export type Range = { from: string; to: string }
export function last(days: number, to = localDay()): Range {
  return { from: shift(to, 1 - days), to }
}
export function valid({ from, to }: Range) {
  // ISO dates are calendar days. UTC subtraction keeps daylight saving out of their distance.
  return (
    isDay(from) && isDay(to) && from <= to && Date.parse(to) - Date.parse(from) <= 365 * 86400000
  )
}
export function rangeFor(params: URLSearchParams) {
  const custom = { from: params.get("from") ?? "", to: params.get("to") ?? "" }
  return valid(custom) ? custom : last(7)
}
