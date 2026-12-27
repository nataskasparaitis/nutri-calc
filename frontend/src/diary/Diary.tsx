import { useMealMove } from "./useMealMove"
import { useMealDrag } from "./useMealDrag"
import { useState } from "react"
import { CopyAction } from "./CopyAction"
import { DiaryRow } from "./DiaryRow"
import { RemoveEntry } from "./RemoveEntry"
import { Receipt } from "./Log"
import { Link, useSearchParams } from "react-router-dom"
import {
  ChevronLeft,
  ChevronRight,
  Plus,
  Coffee,
  Sun,
  MoonStar,
  Apple,
  Utensils,
} from "lucide-react"
import { useRead } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Button, Loading } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { isDay, localDay, shift, useDay } from "./date"
import { type Entry, meals, mealName, entriesPath, type Daily, type Entries } from "./model"
import { NutritionSummary } from "./NutritionSummary"
import "./diary.css"

function Calendar({ day, select }: { day: string; select: (value: string) => void }) {
  const today = localDay()
  return (
    <div className="row wrap spread">
      <div className="row">
        <h1>Food diary</h1>
        {day === today && <b className="today-label">Today</b>}
        <p className="sr" aria-live="polite">
          {day === today ? "Today, " : ""}
          {new Date(day + "T12:00:00").toLocaleDateString("en-GB", {
            weekday: day === today ? undefined : "long",
            day: "numeric",
            month: "long",
            year: "numeric",
          })}
        </p>
      </div>
      <div className="row wrap dates">
        <Button
          className="plain"
          aria-label="Previous day"
          disabled={day === "1000-01-01"}
          onClick={() => select(shift(day, -1))}
        >
          <ChevronLeft />
        </Button>
        <label className="row">
          <span className="sr">Diary date</span>
          <input
            type="date"
            min="1000-01-01"
            max="9999-12-31"
            value={day}
            onChange={(e) => {
              if (isDay(e.target.value)) select(e.target.value)
            }}
          />
        </label>
        <Button
          className="plain"
          aria-label="Next day"
          disabled={day === "9999-12-31"}
          onClick={() => select(shift(day, 1))}
        >
          <ChevronRight />
        </Button>
        {day !== today && (
          <Button className="soft" onClick={() => select(today)}>
            Today
          </Button>
        )}
      </div>
    </div>
  )
}
const icons = { breakfast: Coffee, lunch: Sun, dinner: MoonStar, snack: Apple, other: Utensils }
function MealList({
  data,
  onChange,
  day,
  select,
}: {
  onChange: () => void
  data: Entries
  day: string
  select: (n: number) => void
}) {
  const [confirm, setConfirm] = useState<Entry>()
  const [revealed, reveal] = useState<number>()
  const { move, notice, busy } = useMealMove(data.food_log_entries, onChange)
  const { drag, begin, suppressClick, overlay } = useMealDrag(move, busy)

  return (
    <>
      {!drag && notice}
      {overlay}
      {confirm && (
        <RemoveEntry
          entry={confirm}
          cancel={() => setConfirm(undefined)}
          finish={() => {
            setConfirm(undefined)
            reveal(undefined)
            onChange()
            if (data.food_log_entries.length === 1 && data.pagination.current_page > 1)
              select(data.pagination.current_page - 1)
          }}
        />
      )}
      {data.pagination.total_pages > 1 && (
        <small>
          Showing {data.food_log_entries.length} entries on this page. Nutrition totals cover the
          whole day.
        </small>
      )}
      {[...meals, null].map((meal) => {
        const Icon = icons[meal ?? "other"]
        const entries = data.food_log_entries.filter((entry) => entry.meal === meal)
        if (!meal && !entries.length) return null
        return (
          <section
            className="meal"
            key={meal ?? "none"}
            data-meal={meal ?? "unassigned"}
            data-drop={
              drag &&
              (drag.target === meal ? "target" : drag.entry.meal !== meal ? "available" : "source")
            }
          >
            <div className="row spread">
              <div className="row">
                <span className={"symbol " + meal}>
                  <Icon size={23} />
                </span>
                <div>
                  <h3>{mealName(meal)}</h3>
                  {!entries.length && data.pagination.total_pages <= 1 && (
                    <small>Nothing logged</small>
                  )}
                </div>
              </div>
              <Link
                className="btn soft"
                aria-label={"Add food to " + mealName(meal)}
                to={"/foods?date=" + day + (meal ? "&meal=" + meal : "")}
              >
                <Plus size={19} /> Add
              </Link>
            </div>
            {entries.map((entry) => (
              <DiaryRow
                key={entry.id}
                entry={entry}
                begin={begin}
                dragging={drag?.entry.id === entry.id}
                busy={busy}
                suppressClick={suppressClick}
                remove={() => setConfirm(entry)}
                revealed={revealed === entry.id}
                reveal={(visible) => reveal(visible ? entry.id : undefined)}
              />
            ))}
          </section>
        )
      })}
      <Pager page={data.pagination} select={select} />
    </>
  )
}
export function Diary() {
  const [revision, refresh] = useState(0)
  const day = useDay()
  const [params, setParams] = useSearchParams()
  const page = Number(params.get("page"))
  const user = useAccount()
  const totals = useRead<Daily>(user.id, "users/" + user.id + "/nutrition/daily?date=" + day)
  const entries = useRead<Entries>(
    user.id,
    entriesPath(user.id, day, Number.isSafeInteger(page) && page > 0 ? page : 1),
  )
  return (
    <div className="stack diary">
      <Calendar day={day} select={(date) => setParams({ date })} />
      <Receipt key={day + ":" + revision} day={day} />
      <div className="dashboard">
        <div className="stack">
          {totals.isPending && (
            <div className="card nutrition-loading">
              <Loading>Loading nutrition…</Loading>
            </div>
          )}
          <Failure error={totals.error} retry={totals.refetch} />
          {totals.data && <NutritionSummary data={totals.data} />}
        </div>
        <section className="card meals">
          <div className="row wrap spread">
            <h2>Meals</h2>
            <CopyAction key={day} day={day} />
            {entries.data && <small>{entries.data.pagination.total_entries} logged</small>}
          </div>
          {entries.isPending && <Loading>Loading meals…</Loading>}
          <Failure error={entries.error} retry={entries.refetch} />
          {entries.data && (
            <MealList
              key={day + ":" + page}
              onChange={() => refresh((r) => r + 1)}
              data={entries.data}
              day={day}
              select={(n) => setParams({ date: day, page: String(n) })}
            />
          )}
        </section>
      </div>
    </div>
  )
}
