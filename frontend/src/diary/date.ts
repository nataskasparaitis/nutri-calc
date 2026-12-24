import { useSearchParams } from "react-router-dom"
export function localDay(date = new Date()) {
  return [
    date.getFullYear(),
    String(date.getMonth() + 1).padStart(2, "0"),
    String(date.getDate()).padStart(2, "0"),
  ].join("-")
}
export function shift(day: string, offset: number) {
  const date = new Date(day + "T12:00:00")
  date.setDate(date.getDate() + offset)
  return localDay(date)
}
export function isDay(day: string) {
  return /^[1-9]\d{3}-\d{2}-\d{2}$/.test(day) && shift(day, 0) === day
}
export function useDay() {
  const [params] = useSearchParams()
  const day = params.get("date") ?? ""
  return isDay(day) ? day : localDay()
}
