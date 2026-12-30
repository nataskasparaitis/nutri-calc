import { ChevronDown, Plus, RotateCcw, SlidersHorizontal, Trash2 } from "lucide-react"
import { lazy, Suspense, useId, useMemo, useState } from "react"
import { Button, Field, Loading } from "../ui/controls"
import {
  adjustedPortion,
  batchWeight,
  ingredientInput,
  recalculate,
  resolveIngredient,
  switchMeasure,
  type Adjustments,
  type BatchIngredient,
  type IngredientInput,
  type RecipeBatch,
} from "./recipePortion"
import type { Draft } from "./portion"
import { ServingCount } from "./ServingCount"
import "./ingredientFields.css"

const ExtraIngredientPicker = lazy(() => import("./ExtraIngredientPicker"))

export function useIngredientEdits(batch: RecipeBatch | undefined, draft: Draft) {
  const [edits, setEdits] = useState<Adjustments & { version?: string }>({ amounts: {} })
  const changedSource = edits.version !== undefined && edits.version !== batch?.version
  // The API rounds the displayed batch totals. Scale the original labels for portions.
  const preview = useMemo(
    () => (batch && !changedSource ? recalculate(batch, edits) : null),
    [batch, changedSource, edits],
  )
  const invalid = !!batch && edits.version !== undefined && !preview
  const yieldWeight = preview ? preview.weight_grams : batch && batchWeight(batch)
  const weight = yieldWeight ?? undefined
  const current = adjustedPortion(draft, yieldWeight)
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
      reset={() => setEdits({ amounts: {} })}
      changed={invalid || !!preview?.body}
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
  changed: boolean
}
function IngredientFields({ batch, edits, update, invalid, stale, reset, changed }: Props) {
  const [open, show] = useState(false)
  const [picking, setPicking] = useState(false)
  const id = useId()
  const extras = edits.extras ?? []
  const removed = edits.removed ?? []
  const lines = [...batch.ingredients, ...extras]
  function remove(line: BatchIngredient) {
    if (!line.pendingVersion) {
      update({ ...edits, removed: [...removed, line.item_id] })
      return
    }
    const amounts = { ...edits.amounts }
    delete amounts[line.item_id]
    update({ ...edits, amounts, extras: extras.filter((extra) => extra.item_id !== line.item_id) })
  }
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
            : lines.some((line) => line.millilitres != null)
              ? "Use the units shown for each ingredient."
              : "Portions use the sum of ingredient weights."}{" "}
          Enter amounts for the whole batch. Use 0 to skip an ingredient. Changes apply only to this
          log.
        </p>
        {lines.map((line) =>
          removed.includes(line.item_id) ? (
            <div className="row spread ingredient-extra" key={line.item_id}>
              <small>{line.name} removed</small>
              <Button
                className="plain"
                icon={RotateCcw}
                disabled={stale}
                onClick={() =>
                  update({ ...edits, removed: removed.filter((id) => id !== line.item_id) })
                }
              >
                Undo
              </Button>
            </div>
          ) : (
            <div className={line.extra ? "ingredient-extra" : undefined} key={line.item_id}>
              {line.extra && (
                <div className="row spread">
                  <small>Only in this log</small>
                  <Button
                    className="plain"
                    icon={Trash2}
                    disabled={stale}
                    aria-label={"Remove " + line.name + " from this log"}
                    onClick={() => remove(line)}
                  >
                    Remove
                  </Button>
                </div>
              )}
              <IngredientField
                line={line}
                disabled={stale}
                input={edits.amounts[line.item_id] ?? ingredientInput(line)}
                change={(input) =>
                  update({ ...edits, amounts: { ...edits.amounts, [line.item_id]: input } })
                }
              />
            </div>
          ),
        )}
        <Button
          className="plain"
          icon={Plus}
          disabled={stale}
          onClick={(event) => {
            event.currentTarget.focus({ preventScroll: true })
            setPicking(true)
          }}
        >
          Add ingredient
        </Button>
        {picking && (
          <Suspense fallback={<Loading />}>
            <ExtraIngredientPicker
              included={new Set(lines.map((line) => line.item_id))}
              close={() => setPicking(false)}
              add={(line) => {
                update({ ...edits, extras: [...extras, line] })
                setPicking(false)
              }}
            />
          </Suspense>
        )}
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
            : "Use up to two decimals for counts and weights. Keep at least one ingredient above zero."}
        </p>
      )}
    </div>
  )
}

function IngredientField({
  line,
  input,
  change,
  disabled,
}: {
  line: BatchIngredient
  input: IngredientInput
  change: (input: IngredientInput) => void
  disabled: boolean
}) {
  const measureId = useId()
  const unit = line.millilitres != null ? "ml" : "g"
  const weight = typeof input === "string" && (
    <input
      aria-label={line.name + " (" + unit + ")"}
      disabled={disabled}
      inputMode="decimal"
      value={input}
      onChange={(e) => change(e.target.value)}
    />
  )
  const sizes = line.serving_sizes
  if (!sizes?.length)
    return (
      <label className="ingredient-weight">
        <span>{line.name}</span>
        {weight}
        <span aria-hidden="true">{unit}</span>
      </label>
    )

  const size = typeof input !== "string" && sizes.find((s) => s.name === input.name)
  const { amount } = resolveIngredient(line, input)
  function chooseMeasure(name: string) {
    change(
      switchMeasure(
        line,
        input,
        sizes?.find((option) => option.name === name),
      ),
    )
  }
  return (
    <div className="ingredient-measured">
      <label htmlFor={measureId}>{line.name}</label>
      <div className="ingredient-units">
        <select
          id={measureId}
          aria-label={"Measure for " + line.name}
          disabled={disabled}
          value={size ? size.name : ""}
          onChange={(e) => chooseMeasure(e.target.value)}
        >
          <option value="">Grams</option>
          {sizes.map((s) => (
            <option key={s.name} value={s.name}>
              {s.name}
            </option>
          ))}
        </select>
        {size && typeof input !== "string" ? (
          <>
            <ServingCount
              ingredient={line.name}
              grams={size.grams}
              disabled={disabled}
              value={input.count}
              change={(count) => change({ ...input, count })}
            />
            <small>
              {amount == null
                ? "1 × " + size.name + " = " + size.grams + " g"
                : input.count + " × " + size.grams + " g = " + amount + " g"}
            </small>
          </>
        ) : (
          weight
        )}
      </div>
    </div>
  )
}
