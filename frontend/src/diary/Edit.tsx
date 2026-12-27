import { Trash2, ArrowLeft } from "lucide-react"
import { CopyAction } from "./CopyAction"
import { Suspense, useRef, useState } from "react"
import { useNavigate, useParams, Link } from "react-router-dom"
import { cache, useRead, useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Button, Confirm, Loading, Unsaved } from "../ui/controls"
import { FoodPhoto } from "../foods/FoodPhoto"
import { RecipePhoto } from "../recipes/RecipePhoto"
import "./edit.css"
import { LabelValues } from "../foods/Preview"
import { RecipeNutrition } from "./RecipeNutrition"
import { positive } from "../foods/food"
import { type Entry, entryName } from "./model"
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
      <div className="row spread wrap">
        <h1>Edit portion</h1>
        <Link className="icon-link" to={"/?date=" + day}>
          <ArrowLeft aria-hidden="true" size={18} />
          Back to diary
        </Link>
      </div>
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
  const navigate = useNavigate()
  const saved = useRef(false)
  const edits = useIngredientEdits(entry.batch, draft)
  const source = entry.measure ?? entry.item
  const pack = originalUnit === "grams" ? source?.package_weight_grams : source?.package_volume_ml
  const quantity = portionQuantity(edits.current, source?.serving_grams)
  const portionChanges = changes(entry, edits.current)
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
  const preview = entry.basis?.weight
    ? { total: entry.basis.totals, weight_grams: entry.basis.weight }
    : null
  const values =
    !quantity || edits.invalid
      ? null
      : edits.adjusted
        ? portionNutrition(edits.adjusted, quantity)
        : quantity === original
          ? entry.nutrition
          : preview
            ? portionNutrition(preview, quantity)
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
      <div className="row entry-heading">
        {entry.recipe ? (
          <RecipePhoto recipe={entry.recipe} small />
        ) : (
          <FoodPhoto size="picker" source={entry.item?.image_url} />
        )}
        <h2>{entryName(entry)}</h2>
      </div>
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
          {entry.recipe && !entry.batch && (
            <small>This older entry only has totals. You can still change its portion size.</small>
          )}
          {!body && !edits.invalid && (
            <p role="status">Enter a valid day and a positive amount with up to two decimals.</p>
          )}
          {quantity && !edits.invalid && (
            <div className="stack" aria-live="polite">
              <strong>
                Your portion · {quantity} {originalUnit === "grams" ? "g" : "ml"}
                {entry.estimated && " · Estimated nutrition"}
              </strong>
              {entry.batch && values ? (
                <RecipeNutrition
                  values={values}
                  batch={entry.batch}
                  amounts={edits.adjusted?.body}
                />
              ) : (
                <LabelValues values={values} />
              )}
            </div>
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
        {entry.recipe && entry.batch && entry.batch.ingredients.length > 0 && (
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
      <div className="row wrap spread entry-tools">
        <CopyAction entry={entry} day={entry.eaten_on} disabled={dirty || locked} />
        <Button
          icon={Trash2}
          className="remove-entry"
          disabled={locked}
          onClick={() => setConfirm(true)}
        >
          Remove entry
        </Button>
      </div>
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
    </section>
  )
}
