import { useEffect, useRef, useState } from "react"
import { Link, useNavigate, useSearchParams } from "react-router-dom"
import { useAccount } from "../auth/session"
import { cache, useWrite, useRead } from "../api/client"
import { Failure } from "../api/Failure"
import { Preview } from "../foods/Preview"
import type { Food } from "../foods/food"
import { Button, Loading, Unsaved } from "../ui/controls"
import { useDay } from "./date"
import { type Entry, type Entries, entryName, amount, entriesPath } from "./model"
import { PortionFields } from "./PortionFields"
import { asMeal, portion, type Draft } from "./portion"

export function CheckSave({ date, reset }: { date: string; reset: () => void }) {
  const user = useAccount()
  const result = useRead<Entries>(user.id, entriesPath(user.id, date, 1) + "&per_page=5", true, 0)
  if (result.error) return <Failure error={result.error} retry={result.refetch} />
  if (!result.data || result.isFetching) return <Loading>Checking the latest entries…</Loading>
  return (
    <div className="stack">
      <h3>Latest entries for {date}</h3>
      {result.data.food_log_entries.map((entry) => (
        <p key={entry.id}>
          {entryName(entry)} · {entry.grams} g
        </p>
      ))}
      {!result.data.food_log_entries.length && <p>No entries found</p>}
      <Link to={"/?date=" + date}>View diary</Link>
      <Button className="soft" onClick={reset}>
        I checked. Allow another attempt
      </Button>
    </div>
  )
}
export function Log({ food }: { food: Food }) {
  const user = useAccount()
  const [params] = useSearchParams()
  const day = useDay()
  const navigate = useNavigate()
  const [draft, setDraft] = useState<Draft>({
    date: day,
    meal: asMeal(params.get("meal")) ?? "",
    unit: "grams",
    quantity: cache.getQueryData<string>([user.id, "portion", food.id]) ?? "100",
  })
  useEffect(() => {
    cache.removeQueries({ queryKey: [user.id, "portion", food.id] })
  }, [user.id, food.id])
  const saved = useRef(false)
  const [dirty, setDirty] = useState(false)
  const result = portion(draft, food)
  const request = useWrite<{ food_log_entry: Entry }>(
    "users/" + user.id + "/food_log_entries",
    "POST",
    ({ food_log_entry: entry }) => {
      saved.current = true
      // Refresh on the next screen without fetching the item again as we leave.
      void cache.invalidateQueries({ queryKey: [user.id], refetchType: "none" })
      cache.setQueryData([user.id, "receipt"], entry)
      void navigate("/?date=" + entry.eaten_on, { replace: true })
    },
  )
  const locked = request.isPending || request.error?.uncertain
  return (
    <form
      className="stack"
      onSubmit={(e) => {
        e.preventDefault()
        if (!locked && result) request.mutate(result.body)
      }}
    >
      <Unsaved dirty={dirty || request.isPending} bypass={saved} />
      <fieldset disabled={locked} className="stack">
        <legend>Log portion</legend>
        <PortionFields
          draft={draft}
          update={(draft) => {
            setDraft(draft)
            setDirty(true)
          }}
          serving={food.serving_name}
        />
      </fieldset>
      {result ? (
        <>
          <h3 aria-live="polite">Your portion · {result.grams} g</h3>
          <Preview food={food} grams={result.grams} />
        </>
      ) : (
        <p role="status">
          Enter a valid day and a positive quantity. Use at most two decimal places for the amount
          and resulting grams.
        </p>
      )}
      <Failure error={request.error} />
      {request.error?.uncertain && <CheckSave date={draft.date} reset={request.reset} />}
      <Button type="submit" disabled={locked || !result}>
        {request.isPending ? "Saving…" : "Log food"}
      </Button>
    </form>
  )
}
export function Receipt({ day }: { day: string }) {
  const user = useAccount()
  const [entry] = useState(() => cache.getQueryData<Entry>([user.id, "receipt"]))
  useEffect(() => {
    cache.removeQueries({ queryKey: [user.id, "receipt"] })
  }, [user.id])
  if (!entry || entry.eaten_on !== day) return null
  return (
    <div role="status" className="row spread wrap receipt">
      <span>
        {entryName(entry)} logged · {entry.grams} g · {amount(entry.nutrition?.calories, "kcal")}
      </span>
      <Link to={"/add?date=" + day + (entry.meal ? "&meal=" + entry.meal : "")}>
        Add another food
      </Link>
    </div>
  )
}
