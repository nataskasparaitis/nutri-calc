import { Plus, Trash2 } from "lucide-react"
import { useState, useRef } from "react"
import { Button, Field } from "../ui/controls"
import { labelUnit } from "./food"
import {
  servingSizes,
  sizeAmount,
  sizeLabel,
  type ServingSource,
  type ServingSize,
} from "./servings"

type Row = { id: number; saved?: ServingSize }

export function ServingFields({
  food,
  unit,
  errors,
  changed,
}: {
  food?: ServingSource
  unit: "g" | "ml"
  errors: Record<string, string>
  changed: () => void
}) {
  const volume = unit === "ml"
  const amountKey = volume ? "serving_millilitres" : "serving_grams"
  const sizes = servingSizes(food).filter((size) => (size.millilitres != null) === volume)
  const changingUnit = food && labelUnit(food) !== unit
  const [rows, setRows] = useState<Row[]>(() => {
    return sizes.length ? sizes.map((saved, id) => ({ id, saved })) : [{ id: 0 }]
  })
  const next = useRef(rows.length)
  const single = rows.length === 1 ? rows[0]?.saved : undefined
  function update(nextRows: Row[]) {
    setRows(nextRows)
    changed()
  }
  return (
    <section className="stack serving-fields">
      <div>
        <h2>
          {rows.length > 1 ? "Serving sizes" : single ? "Serving size" : "Serving size (optional)"}
        </h2>
        {single && (
          <p className="small">
            <strong>
              Saved serving · {single.name} · {sizeLabel(single)}
            </strong>
          </p>
        )}
        <p className="muted small">
          {volume
            ? "Log drinks by count. For example, name a serving Shot and enter how many ml your glass holds."
            : "A serving lets you log food by count. For example, you can weigh a whole tomato and one slice separately."}
        </p>
        {!sizes.length && food?.serving_name && (
          <p role="status">
            {changingUnit
              ? "Changing the label unit replaces the previous serving sizes. Enter new sizes in " +
                unit +
                " if needed."
              : "This drink has weighed servings. Adding a volume serving replaces them. Leave both fields blank to keep them."}
          </p>
        )}
        {!single && rows.length === 1 && (
          <p className="muted small">
            Fill in both fields or leave both blank to log by {volume ? "millilitres" : "grams"}{" "}
            only.
          </p>
        )}
      </div>
      {(rows.length === 0 || changingUnit) && (
        <input type="hidden" name="remove_serving" value="1" />
      )}
      {rows.map(({ id, saved }, index) => {
        const removable = !!saved || rows.length > 1
        const hint = rows.length === 1
        return (
          <div
            className="serving-row"
            key={id}
            role="group"
            aria-label={"Serving size " + (index + 1)}
          >
            <div className="pair">
              <Field
                label="Serving name"
                name="serving_name"
                hint={
                  hint
                    ? volume
                      ? "What you count, such as a shot, glass or cup."
                      : "What you count, such as a slice, egg or bar."
                    : undefined
                }
                placeholder={volume ? "e.g. Shot" : "e.g. Slice"}
                required={!!saved}
                maxLength={60}
                defaultValue={saved?.name}
                error={errors["serving_name_" + index]}
              />
              <Field
                label={volume ? "Serving volume (ml)" : "Serving weight (g)"}
                name={amountKey}
                hint={
                  hint
                    ? volume
                      ? "Millilitres in one serving, separate from the bottle’s total volume."
                      : "Grams in one serving. Weigh it separately from the whole pack."
                    : undefined
                }
                inputMode="decimal"
                placeholder="e.g. 40"
                required={!!saved}
                defaultValue={saved && sizeAmount(saved)}
                error={errors[amountKey + "_" + index]}
              />
            </div>
            {removable && (
              <Button
                className="plain"
                icon={Trash2}
                aria-label={"Remove serving " + (index + 1)}
                onClick={() => update(rows.filter((row) => row.id !== id))}
              />
            )}
          </div>
        )
      })}
      <Button
        className="soft"
        icon={Plus}
        onClick={() => update([...rows, { id: next.current++ }])}
      >
        Add serving size
      </Button>
    </section>
  )
}
