import { Plus, BookOpen } from "lucide-react"
import { lazy, Suspense } from "react"
import type { BatchData } from "../recipes/Batch"
import type { Recipe } from "../recipes/model"
import { LabelValues, NutritionLabel, Preview } from "../foods/Preview"
import { portionLabel } from "./model"
import { useIngredientEdits } from "./IngredientFields"
import { portionNutrition } from "./recipePortion"
import { useEffect, useRef, useState } from "react"
import { Link, useNavigate, useSearchParams } from "react-router-dom"
import { useAccount } from "../auth/session"
import { cache, useWrite, useRead } from "../api/client"
import { Failure } from "../api/Failure"
import type { Food } from "../foods/food"
import { Button, Loading, Unsaved } from "../ui/controls"
import { useDay } from "./date"
import { type Entry, type Entries, entryName, amount, entriesPath, mealName } from "./model"
import { PortionFields } from "./PortionFields"
import { asMeal, foodAmount, portion, type Draft } from "./portion"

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
          {entryName(entry)} · {portionLabel(entry)}
        </p>
      ))}
      {!result.data.food_log_entries.length && <p>No entries found</p>}
      <Link className="btn" to={"/?date=" + date}>
        <BookOpen aria-hidden="true" size={18} />
        View diary
      </Link>
      <Button className="soft" onClick={reset}>
        I checked. Allow another attempt
      </Button>
    </div>
  )
}
export const RecipeCost = lazy(() =>
  import("../recipes/RecipeCost").then((m) => ({ default: m.RecipeCost })),
)
function Estimate({
  batch,
  grams,
}: {
  batch: Pick<BatchData, "weight_grams" | "total">
  grams: number
}) {
  const nutrition = portionNutrition(batch, grams)
  return (
    <>
      <LabelValues values={nutrition} />
      <small>Estimate based on the batch totals. The diary uses unrounded values.</small>
    </>
  )
}
type Source = { food: Food; batch?: never } | { food: Recipe; batch: BatchData }
export function Log({ food, batch }: Source) {
  const user = useAccount()
  const [params] = useSearchParams()
  const day = useDay()
  const navigate = useNavigate()
  const initial = batch ? null : foodAmount(food)
  const [draft, setDraft] = useState<Draft>({
    date: day,
    meal: asMeal(params.get("meal")) ?? "",
    unit: initial?.unit ?? "grams",
    quantity: initial?.quantity ?? "100",
  })
  const saved = useRef(false)
  const [dirty, setDirty] = useState(false)
  const edits = useIngredientEdits(batch?.batch, draft, setDraft)
  const result = edits.invalid
    ? null
    : portion(edits.current, food, batch ? "recipe_id" : "item_id")
  const preview = edits.adjusted ?? batch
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
      className="stack portion-form"
      onSubmit={(e) => {
        e.preventDefault()
        if (!locked && result) request.mutate({ ...result.body, ...edits.adjusted?.body })
      }}
    >
      <Unsaved
        dirty={dirty || !!edits.adjusted || edits.invalid || request.isPending}
        bypass={saved}
      />
      <fieldset disabled={locked} className="stack">
        <legend className="sr">Log portion</legend>
        {batch && preview && (!edits.adjusted || food.serving_name) && (
          <p>
            {preview.weight_grams} g ·{" "}
            {batch.batch?.cooked_weight_grams ? "Cooked weight" : "Sum of ingredient weights"}
            {food.serving_name && " · 1 " + food.serving_name + " = " + food.serving_grams + " g"}
          </p>
        )}
        <PortionFields
          draft={edits.current}
          pack={initial?.pack}
          update={(draft) => {
            edits.update(draft)
            setDirty(true)
          }}
          serving={draft.unit === "millilitres" ? undefined : food.serving_name}
        >
          {edits.fields}
        </PortionFields>
      </fieldset>
      {result ? (
        <>
          <h2 aria-live="polite">
            {initial?.pack === result.quantity ? "Whole pack" : "Your portion"} · {result.quantity}{" "}
            {draft.unit === "millilitres" ? "ml" : "g"}
            {draft.meal && " · " + mealName(draft.meal)}
          </h2>
          {batch ? (
            <Estimate batch={edits.adjusted ?? batch} grams={result.quantity} />
          ) : (
            <Preview food={food} quantity={result.quantity} />
          )}
        </>
      ) : edits.invalid ? null : !draft.quantity && initial ? (
        <p role="status">Enter the amount you had in {draft.unit}.</p>
      ) : (
        <p role="status">
          Enter a valid day and a positive quantity. Use at most two decimal places for the amount
          and resulting portion.
        </p>
      )}
      {request.error?.status === 409 ? (
        <p role="alert" className="error">
          This recipe changed. Reload the page to see the latest ingredients.
        </p>
      ) : (
        <Failure error={request.error} />
      )}
      {request.error?.uncertain && <CheckSave date={draft.date} reset={request.reset} />}
      <Button icon={Plus} type="submit" disabled={locked || !result}>
        {request.isPending ? "Saving…" : batch ? "Log recipe" : "Log food"}
      </Button>
      {!batch && result?.quantity !== 100 && <NutritionLabel food={food} />}
      {batch && (
        <Suspense fallback={<Loading />}>
          <RecipeCost
            id={food.id}
            grams={result?.quantity}
            amounts={edits.adjusted?.body}
            invalid={!result}
          />
        </Suspense>
      )}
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
        {entryName(entry)} logged · {portionLabel(entry)} ·{" "}
        {amount(entry.nutrition?.calories, "kcal")}
      </span>
      <Link
        className="icon-link"
        to={"/foods?date=" + day + (entry.meal ? "&meal=" + entry.meal : "")}
      >
        <Plus aria-hidden="true" size={18} />
        Add another food{entry.meal && " to " + mealName(entry.meal)}
      </Link>
    </div>
  )
}
