import { fractionLabel, portionLabel, menuQuantity } from "./portionLabel"
import { Check, Plus, BookOpen } from "lucide-react"
import { lazy, Suspense, useEffect, useRef, useState } from "react"
import type { BatchData } from "../recipes/Batch"
import type { Recipe } from "../recipes/model"
import { MenuEstimate, estimate, type MeasuredBatch } from "./MenuEstimate"
import { Combo, combination, emptyPart } from "./Combo"
import { NutritionLabel, Preview, LabelValues } from "../foods/Preview"
import { RecipeNutrition } from "./RecipeNutrition"
import { useIngredientEdits } from "./IngredientFields"
import { portionNutrition } from "./recipePortion"
import { Link, useNavigate, useSearchParams } from "react-router-dom"
import { useAccount } from "../auth/session"
import { cache, useWrite, useRead } from "../api/client"
import { Failure } from "../api/Failure"
import { labelValues, portionMenu, type Food } from "../foods/food"
import { Button, Loading, Unsaved } from "../ui/controls"
import { useDay } from "./date"
import { type Entry, type Entries, entryName, amount, entriesPath, mealName } from "./model"
import { PortionFields } from "./PortionFields"
import { asMeal, defaultAmount, foodAmount, portion, type Draft } from "./portion"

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
type Source = { food: Food; batch?: never } | { food: Recipe; batch: BatchData }
export function Log({ food, batch }: Source) {
  const user = useAccount()
  const [params] = useSearchParams()
  const day = useDay()
  const navigate = useNavigate()
  const initial =
    batch && batch.weight_grams == null
      ? { unit: "batch_fraction" as const, quantity: "", pack: null }
      : batch
        ? { unit: "grams" as const, quantity: defaultAmount, pack: null }
        : foodAmount(food)
  const [draft, setDraft] = useState<Draft>({
    date: day,
    meal: asMeal(params.get("meal")) ?? "",
    unit: initial.unit,
    quantity: initial.quantity,
  })
  const saved = useRef(false)
  const [dirty, setDirty] = useState(false)
  const edits = useIngredientEdits(batch?.batch, draft)
  const result = edits.invalid
    ? null
    : portion(edits.current, food, batch ? "recipe_id" : "item_id")
  const choices = !batch ? food.menu_choices : undefined
  const assortment = !batch && food.menu_assortment
  const [parts, setParts] = useState([emptyPart])
  const [measured, setMeasured] = useState<MeasuredBatch | null>(null)
  const canEstimate =
    !batch &&
    !choices &&
    portionMenu(food) &&
    Object.values(labelValues(food)).every((n) => n == null)
  const measuring = canEstimate && measured
  const personal = measuring && result ? estimate(measuring, result.quantity) : null
  const meal = choices && result ? combination(choices, parts, result.quantity) : personal
  const incomplete = (!!choices || !!measuring) && !meal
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
  const form = useRef<HTMLFormElement>(null)
  useEffect(() => {
    if (!batch) form.current?.focus({ preventScroll: true })
  }, [batch])
  const locked = request.isPending || request.error?.uncertain
  const fractional = edits.current.unit === "batch_fraction"
  const reference =
    draft.unit !== "portions" &&
    draft.unit !== "servings" &&
    !draft.quarters &&
    result?.quantity === 100
  return (
    <form
      ref={form}
      tabIndex={-1}
      aria-label={batch ? "Log recipe portion" : "Log food portion"}
      className="stack portion-form"
      onSubmit={(e) => {
        e.preventDefault()
        if (!locked && result && !incomplete)
          request.mutate({
            ...result.body,
            ...edits.adjusted?.body,
            menu_components: meal?.components,
            menu_yield: personal?.portions,
          })
      }}
    >
      <Unsaved
        dirty={
          (dirty && (!!batch || !!draft.quantity)) ||
          !!edits.adjusted ||
          edits.invalid ||
          request.isPending
        }
        bypass={saved}
      />
      <fieldset disabled={locked} className="stack">
        <legend className="sr">Log portion</legend>
        <PortionFields
          draft={edits.current}
          pack={initial.pack}
          batchWeight={edits.weight}
          update={(draft) => {
            setDraft(draft)
            setDirty(true)
          }}
          serving={food}
          hideAmount={assortment}
        >
          {edits.fields}
        </PortionFields>
        {canEstimate && (
          <MenuEstimate
            batch={measured}
            change={(next) => {
              setMeasured(next)
              setDirty(true)
            }}
          />
        )}
        {choices && (
          <Combo
            choices={choices}
            assortment={assortment}
            rows={parts}
            change={(next) => {
              setParts(next)
              setDirty(true)
            }}
          />
        )}
      </fieldset>
      {incomplete ? (
        <p className="small muted" role="status">
          {measuring
            ? "Add a labelled ingredient and enter positive amounts for the batch and portions."
            : "Choose an item and enter its amount to see the meal estimate."}
        </p>
      ) : !batch && (reference || !draft.quantity) ? (
        <NutritionLabel food={food} />
      ) : result ? (
        <>
          <h2 aria-live="polite">
            {initial.unit === "portions" ? (
              (meal ? "Estimate · " : "") +
              (assortment ? "Selected items" : menuQuantity(result.quantity)) +
              (draft.meal ? " · " + mealName(draft.meal) : "")
            ) : reference ? (
              "Nutrition per 100 g"
            ) : (
              <>
                {fractional
                  ? fractionLabel(result.quantity)
                  : initial.pack === result.quantity
                    ? "Whole pack"
                    : edits.weight === result.quantity
                      ? "Whole batch"
                      : "Your portion"}{" "}
                {!fractional && (
                  <>
                    · {result.quantity} {initial.unit === "millilitres" ? "ml" : "g"}
                  </>
                )}
                {draft.meal && " · " + mealName(draft.meal)}
                {edits.preview?.estimated && " · Estimated nutrition"}
              </>
            )}
          </h2>
          {batch ? (
            <RecipeNutrition
              values={portionNutrition(edits.preview ?? batch, result.quantity, fractional)}
              batch={edits.preview?.batch ?? batch.batch}
              quantities={edits.preview?.quantities}
            />
          ) : meal ? (
            <LabelValues values={meal.values} />
          ) : (
            <Preview food={food} quantity={result.quantity} />
          )}
        </>
      ) : edits.invalid ? null : fractional && batch ? (
        <>
          <h2>Whole recipe</h2>
          <RecipeNutrition
            values={portionNutrition(edits.preview ?? batch, 1, true)}
            batch={edits.preview?.batch ?? batch.batch}
            quantities={edits.preview?.quantities}
          />
        </>
      ) : batch && draft.unit === "grams" && Number(edits.current.quantity) > 99999.99 ? (
        <p role="status">Choose a smaller portion. The maximum is 99,999.99 g.</p>
      ) : !edits.current.quantity ? (
        <p role="status">Enter the amount you had in {draft.unit}.</p>
      ) : (
        <p role="status">
          Enter a valid day and a positive quantity. Use at most two decimal places for the amount
          and resulting portion.
        </p>
      )}
      {request.error?.status === 409 ? (
        <p role="alert" className="error">
          {batch
            ? "This recipe changed. Reload the page to see the latest ingredients."
            : "An ingredient changed. Remove it and select it again to refresh the label."}
        </p>
      ) : (
        <Failure error={request.error} />
      )}
      {request.error?.uncertain && <CheckSave date={draft.date} reset={request.reset} />}
      <Button icon={batch ? Plus : Check} type="submit" disabled={locked || !result || incomplete}>
        {request.isPending ? "Saving…" : batch ? "Log recipe" : "Save to diary"}
      </Button>
      {!batch && !meal && result && result.quantity !== (portionMenu(food) ? 1 : 100) && (
        <NutritionLabel food={food} collapsible />
      )}
      {batch && (
        <Suspense fallback={<Loading />}>
          <RecipeCost
            id={food.id}
            grams={fractional ? undefined : result?.quantity}
            fraction={fractional ? result?.quantity : undefined}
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
