import { ChevronDown, RotateCcw, SlidersHorizontal } from "lucide-react"
import { useId, useMemo, useState } from "react"
import { Button, Field } from "../ui/controls"
import { batchWeight, recalculate, type Adjustments, type RecipeBatch } from "./recipePortion"
import { shareAmount, type Draft } from "./portion"
import "./ingredientFields.css"

export function useIngredientEdits(batch: RecipeBatch | undefined, draft: Draft) {
  const [edits, setEdits] = useState<Adjustments & { version?: string }>({ grams: {} })
  const changedSource = edits.version !== undefined && edits.version !== batch?.version
  // The API rounds the displayed batch totals. Scale the original labels for portions.
  const preview = useMemo(
    () => (batch && !changedSource ? recalculate(batch, edits) : null),
    [batch, changedSource, edits],
  )
  const invalid = !!batch && edits.version !== undefined && !preview
  const weight = preview?.weight_grams ?? (batch ? batchWeight(batch) : undefined)
  const current =
    weight && draft.unit === "grams" && draft.quarters
      ? { ...draft, quantity: String(shareAmount(weight, draft.quarters)) }
      : draft
  function change(values: Adjustments) {
    setEdits({ ...values, version: batch?.version })
  }
  const fields = batch?.ingredients.length ? (
    <IngredientFields
      batch={batch}
      edits={edits}
      update={change}
      invalid={invalid}
      stale={changedSource}
      reset={() => setEdits({ grams: {} })}
    />
  ) : null
  return { current, weight, fields, invalid, preview, adjusted: preview?.body ? preview : null }
}

type Props = {
  batch: RecipeBatch
  edits: Adjustments
  update: (edits: Adjustments) => void
  invalid: boolean
  stale: boolean
  reset: () => void
}
function IngredientFields({ batch, edits, update, invalid, stale, reset }: Props) {
  const [open, show] = useState(false)
  const id = useId()
  const changed = Object.keys(edits.grams).length > 0 || edits.cooked !== undefined
  return (
    <div className="ingredient-adjust">
      <Button
        className="soft"
        icon={SlidersHorizontal}
        aria-expanded={open}
        aria-controls={id}
        onClick={() => show(!open)}
      >
        Adjust ingredients {changed && !invalid && !open && "· edited"}
        <ChevronDown size={18} aria-hidden="true" />
      </Button>
      <div id={id} hidden={!open}>
        <p className="small">
          {batch.cooked_weight_grams
            ? "Portions use the cooked weight."
            : batch.ingredients.some((line) => line.millilitres != null)
              ? "Use the units shown for each ingredient."
              : "Portions use the sum of ingredient weights."}{" "}
          Enter amounts for the whole batch. Use 0 to skip an ingredient. Changes apply only to this
          log.
        </p>
        {batch.ingredients.map((line) => (
          <label key={line.item_id}>
            <span>{line.name}</span>
            <input
              aria-label={line.name + (line.millilitres != null ? " (ml)" : " (g)")}
              disabled={stale}
              inputMode="decimal"
              value={edits.grams[line.item_id] ?? String(line.millilitres ?? line.grams)}
              onChange={(e) =>
                update({ ...edits, grams: { ...edits.grams, [line.item_id]: e.target.value } })
              }
            />
            <span aria-hidden="true">{line.millilitres != null ? "ml" : "g"}</span>
          </label>
        ))}
        {batch.cooked_weight_grams != null && (
          <Field
            label="Cooked weight for this batch (g)"
            inputMode="decimal"
            disabled={stale}
            value={edits.cooked ?? String(batch.cooked_weight_grams)}
            onChange={(e) => update({ ...edits, cooked: e.target.value })}
          />
        )}
        {changed && (
          <div className="row">
            <Button className="plain" icon={RotateCcw} onClick={reset}>
              Reset
            </Button>
          </div>
        )}
      </div>
      {invalid && (
        <p role="alert" className="error">
          {stale
            ? "This batch changed. Reset ingredients to continue."
            : "Enter valid weights with up to two decimals. Keep at least one ingredient above zero."}
        </p>
      )}
    </div>
  )
}
