import { Trash2, ArrowLeftRight, ArrowLeft } from "lucide-react"
import { CopyAction } from "./CopyAction"
import { Suspense, useRef, useState } from "react"
import { useNavigate, useParams, Link } from "react-router-dom"
import { cache, useRead, useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Button, Confirm, Dialog, Loading, Unsaved } from "../ui/controls"
import { SearchList } from "../foods/FoodPicker"
import { LabelValues, Preview } from "../foods/Preview"
import { RecipeNutrition } from "./RecipeNutrition"
import { positive, labelUnit, type Food } from "../foods/food"
import { type Entry, entryName, amount, portionLabel } from "./model"
import { changes } from "./change"
import { portionQuantity, type Draft } from "./portion"
import { PortionFields } from "./PortionFields"
import { CheckSave, RecipeCost } from "./Log"
import { useIngredientEdits } from "./IngredientFields"
import { batchWeight, loggedAmounts, portionNutrition } from "./recipePortion"
import { useDay } from "./date"

export function Edit() {
  const user = useAccount()
  const { id } = useParams()
  const day = useDay()
  const valid = /^[1-9]\d*$/.test(id ?? "")
  const path = "users/" + user.id + "/food_log_entries/" + id
  const entry = useRead<{ food_log_entry: Entry }>(user.id, path, valid)
  return (
    <div className="narrow stack portion-editor">
      <h1>Edit portion</h1>
      <Link className="icon-link" to={"/?date=" + day}>
        <ArrowLeft aria-hidden="true" size={18} />
        Back to diary
      </Link>
      {!valid ? (
        <p>Invalid entry.</p>
      ) : entry.error ? (
        <Failure error={entry.error} retry={entry.refetch} />
      ) : entry.data ? (
        <Editor key={id} entry={entry.data.food_log_entry} path={path} />
      ) : (
        <Loading />
      )}
    </div>
  )
}
function Editor({ entry, path }: { entry: Entry; path: string }) {
  const user = useAccount()
  const originalUnit = entry.millilitres != null ? "millilitres" : "grams"
  const original = entry.millilitres ?? entry.grams
  const [draft, update] = useState<Draft>(() => ({
    date: entry.eaten_on,
    meal: entry.meal ?? "",
    unit: entry.measure?.servings ? "servings" : originalUnit,
    quantity: String(entry.measure?.servings ?? original),
    quarters: entry.batch && original === batchWeight(entry.batch) ? 4 : undefined,
  }))
  const [confirm, setConfirm] = useState(false)
  const [picking, setPicking] = useState(false)
  const [food, setFood] = useState<Food>()
  const navigate = useNavigate()
  const saved = useRef(false)
  const edits = useIngredientEdits(food ? undefined : entry.batch, draft)
  const source = food ? undefined : (entry.measure ?? entry.item)
  const pack = originalUnit === "grams" ? source?.package_weight_grams : source?.package_volume_ml
  const quantity = portionQuantity(edits.current, source?.serving_grams)
  const portionChanges = changes(entry, edits.current, food)
  const body =
    !portionChanges || edits.invalid
      ? null
      : edits.adjusted
        ? {
            ...portionChanges,
            ...edits.adjusted.body,
            [draft.unit]: draft.unit === "servings" ? positive(draft.quantity) : quantity,
          }
        : portionChanges
  const calories = entry.nutrition?.calories
  const estimate =
    calories != null && quantity && original > 0
      ? Number(((calories * quantity) / original).toFixed(2))
      : null
  const dirty = !body || !!Object.keys(body).length
  function finish(date: string) {
    saved.current = true
    void cache.invalidateQueries({ queryKey: [user.id], refetchType: "none" })
    void navigate("/?date=" + date, { replace: true })
  }
  const patch = useWrite<{ food_log_entry: Entry }>(path, "PATCH", (result) =>
    finish(result.food_log_entry.eaten_on),
  )
  const remove = useWrite<void>(path, "DELETE", () => finish(entry.eaten_on))
  const busy = patch.isPending || remove.isPending
  const missing = patch.error?.status === 404 || remove.error?.status === 404
  const locked = busy || missing || patch.error?.uncertain || remove.error?.uncertain
  return (
    <section className="card stack">
      <Unsaved dirty={dirty || busy} bypass={saved} />
      <h2>{entryName(entry)}</h2>
      <form
        className="stack portion-form"
        onSubmit={(e) => {
          e.preventDefault()
          if (!locked && dirty && body) patch.mutate(body)
        }}
      >
        <fieldset disabled={locked} className="stack">
          <legend className="sr">Update portion</legend>
          <PortionFields
            editing
            pack={pack}
            serving={
              originalUnit === "grams" && source?.serving_grams ? source.serving_name : undefined
            }
            servingGrams={source?.serving_grams}
            draft={edits.current}
            update={update}
            batchWeight={edits.weight}
          >
            {edits.fields}
          </PortionFields>
          {!food && entry.recipe && !entry.batch && (
            <small>This older entry only has totals. You can still change its portion size.</small>
          )}
          {!body && !edits.invalid && (
            <p role="status">Enter a valid day and a positive amount with up to two decimals.</p>
          )}
          {food ? (
            <>
              <h3>Replace with {food.name}</h3>
              <Preview food={food} quantity={positive(draft.quantity)} />
              <Button
                className="soft"
                onClick={() => {
                  setFood(undefined)
                  update({ ...draft, unit: originalUnit, quantity: String(original) })
                }}
              >
                Keep original
              </Button>
            </>
          ) : entry.batch && edits.adjusted && quantity ? (
            <div className="stack" aria-live="polite">
              <small>
                Saved · {portionLabel(entry)} · {amount(calories, "kcal")}
              </small>
              <strong>New portion · {quantity} g</strong>
              <RecipeNutrition
                values={portionNutrition(edits.adjusted, quantity)}
                batch={entry.batch}
                amounts={edits.adjusted.body}
              />
            </div>
          ) : (
            !edits.invalid &&
            quantity && (
              <div aria-live="polite">
                <small>
                  Saved · {portionLabel(entry)} · {amount(calories, "kcal")}
                </small>
                {quantity !== original && (
                  <p>
                    <strong>
                      New · {quantity} {originalUnit === "grams" ? "g" : "ml"} ·{" "}
                      {amount(estimate, "kcal")}
                    </strong>{" "}
                    (estimate)
                  </p>
                )}
              </div>
            )
          )}
        </fieldset>
        {patch.error?.status === 409 ? (
          <p role="alert" className="error">
            This entry changed. Reload the page to see the latest ingredients.
          </p>
        ) : (
          <Failure error={patch.error} />
        )}
        {patch.error?.uncertain && <CheckSave date={draft.date} reset={patch.reset} />}
        <div className="row wrap">
          <Button type="submit" disabled={!dirty || locked || !body}>
            Save changes
          </Button>
        </div>
        {!food && entry.recipe && entry.batch && entry.batch.ingredients.length > 0 && (
          <Suspense fallback={<Loading />}>
            <RecipeCost
              id={entry.recipe.id}
              grams={quantity ?? undefined}
              invalid={!quantity || edits.invalid}
              amounts={loggedAmounts(entry.id, entry.batch, edits.adjusted?.body)}
            />
          </Suspense>
        )}
      </form>
      <div className="row wrap">
        {!food && (
          <Button
            icon={ArrowLeftRight}
            className="soft"
            disabled={locked}
            onClick={() => setPicking(true)}
          >
            Replace food
          </Button>
        )}
        <CopyAction entry={entry} day={entry.eaten_on} disabled={dirty || locked} />
        <Button icon={Trash2} className="plain" disabled={locked} onClick={() => setConfirm(true)}>
          Remove entry
        </Button>
      </div>
      <details className="saved-nutrition">
        <summary>Original portion and nutrition</summary>
        <p>
          {portionLabel(entry)} · {entry.eaten_on} · {entry.meal ?? "Unassigned"}
        </p>
        <LabelValues values={entry.nutrition} />
        <p className="small muted">
          Changing the amount keeps the original nutrition per{" "}
          {originalUnit === "grams" ? "gram" : "millilitre"}. Replacing the food uses its current
          label.
        </p>
      </details>
      {missing && <Button onClick={() => finish(entry.eaten_on)}>Refresh diary</Button>}
      {confirm && (
        <Confirm
          title={"Remove " + entryName(entry) + "?"}
          action="Remove"
          busy={busy}
          cancel={() => setConfirm(false)}
          confirm={() => {
            if (missing || remove.error?.uncertain) finish(entry.eaten_on)
            else remove.mutate(undefined)
          }}
        >
          <p>This removes the portion logged on {entry.eaten_on}.</p>
          <Failure error={remove.error} />
        </Confirm>
      )}
      {picking && (
        <Dialog title="Choose a replacement" close={() => setPicking(false)}>
          <SearchList
            active
            choose={(_, choice) => {
              if (choice.id !== entry.item?.id) {
                setFood(choice)
                const unit = labelUnit(choice) === "ml" ? "millilitres" : "grams"
                if (unit !== draft.unit) update({ ...draft, unit, quantity: "" })
              }
              setPicking(false)
            }}
          />
        </Dialog>
      )}
    </section>
  )
}
