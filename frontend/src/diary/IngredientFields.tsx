import { ChevronDown, RotateCcw, SlidersHorizontal } from "lucide-react"
import { useId, useState } from "react"
import { positive } from "../foods/food"
import { Button, Field } from "../ui/controls"
import { batchWeight, recalculate, type Adjustments, type RecipeBatch } from "./recipePortion"
import type { Draft } from "./portion"
import "./ingredientFields.css"

export function useIngredientEdits(
  batch: RecipeBatch | undefined,
  draft: Draft,
  setDraft: (d: Draft) => void,
  original?: number,
) {
  const [edits, setEdits] = useState<Adjustments & { version?: string }>({ grams: {} })
  const [whole, setWhole] = useState(
    () => original === undefined || (!!batch && original === batchWeight(batch)),
  )
  const changedSource = edits.version !== undefined && edits.version !== batch?.version
  const adjusted = batch && edits.version && !changedSource ? recalculate(batch, edits) : null
  const invalid = !!batch && edits.version !== undefined && !adjusted
  const weight = adjusted?.weight_grams
  const current: Draft =
    whole && adjusted?.body ? { ...draft, unit: "grams", quantity: String(weight) } : draft
  function update(value: Draft) {
    if (value.quantity !== current.quantity || value.unit !== current.unit) {
      setWhole(
        !!batch &&
          value.unit === "grams" &&
          positive(value.quantity) === (weight ?? batchWeight(batch)),
      )
    } else value = { ...value, unit: draft.unit, quantity: draft.quantity }
    setDraft(value)
  }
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
      weight={adjusted?.weight_grams ?? batchWeight(batch)}
      reset={() => setEdits({ grams: {} })}
      whole={
        current.unit === "grams" && positive(current.quantity) === (weight ?? batchWeight(batch))
      }
      useWhole={() => {
        const grams = weight ?? batchWeight(batch)
        setWhole(true)
        if (!adjusted?.body) setDraft({ ...draft, unit: "grams", quantity: String(grams) })
      }}
    />
  ) : null
  return { current, update, fields, invalid, adjusted: adjusted?.body ? adjusted : null }
}

type Props = {
  batch: RecipeBatch
  edits: Adjustments
  update: (edits: Adjustments) => void
  invalid: boolean
  stale: boolean
  reset: () => void
  weight: number
  whole: boolean
  useWhole: () => void
}
function IngredientFields({
  batch,
  edits,
  update,
  invalid,
  stale,
  reset,
  weight,
  whole,
  useWhole,
}: Props) {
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
          Enter grams for the whole batch. Use 0 to skip an ingredient. Your saved recipe stays the
          same.
        </p>
        {batch.ingredients.map((line) => (
          <label key={line.item_id}>
            <span>{line.name}</span>
            <input
              aria-label={line.name + " (g)"}
              disabled={stale}
              inputMode="decimal"
              value={edits.grams[line.item_id] ?? String(line.grams)}
              onChange={(e) =>
                update({ ...edits, grams: { ...edits.grams, [line.item_id]: e.target.value } })
              }
            />
            <span aria-hidden="true">g</span>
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
        <div className="row wrap spread">
          {!invalid &&
            (whole ? (
              <strong>Whole batch · {weight} g</strong>
            ) : (
              <Button className="plain" disabled={weight > 99999.99} onClick={useWhole}>
                Use whole batch · {weight} g
              </Button>
            ))}
          {changed && (
            <Button className="plain" icon={RotateCcw} onClick={reset}>
              Reset
            </Button>
          )}
        </div>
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
