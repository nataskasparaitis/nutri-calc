import { Plus, Trash2 } from "lucide-react"
import { useState, useRef } from "react"
import { Button, Field } from "../ui/controls"
import { servingSizes, type ServingSource, type ServingSize } from "./servings"

type Row = { id: number; saved?: ServingSize }

export function ServingFields({
  food,
  errors,
  changed,
}: {
  food?: ServingSource
  errors: Record<string, string>
  changed: () => void
}) {
  const [rows, setRows] = useState<Row[]>(() => {
    const sizes = servingSizes(food)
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
              Saved serving · {single.name} · {single.grams} g
            </strong>
          </p>
        )}
        <p className="muted small">
          A serving lets you log food by count. For example, you can weigh a whole tomato and one
          slice separately.
        </p>
        {!single && rows.length === 1 && (
          <p className="muted small">
            Fill in both fields or leave both blank to log by grams only.
          </p>
        )}
      </div>
      {rows.length === 0 && <input type="hidden" name="remove_serving" value="1" />}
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
                hint={hint ? "What you count, such as a slice, egg or bar." : undefined}
                placeholder="e.g. Slice"
                required={!!saved}
                maxLength={60}
                defaultValue={saved?.name}
                error={errors["serving_name_" + index]}
              />
              <Field
                label="Serving weight (g)"
                name="serving_grams"
                hint={
                  hint
                    ? "Grams in one serving. Weigh it separately from the whole pack."
                    : undefined
                }
                inputMode="decimal"
                placeholder="e.g. 40"
                required={!!saved}
                defaultValue={saved?.grams}
                error={errors["serving_grams_" + index]}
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
