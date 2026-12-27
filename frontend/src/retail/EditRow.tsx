import { labelUnit } from "../foods/food"
import { useState, type SubmitEvent } from "react"
import { Button, Field } from "../ui/controls"
import { keys, names } from "../diary/model"
import { barcodeError } from "../foods/barcodeCheck"
import type { Row, Selection } from "./publication"
export function EditRow({
  row,
  current,
  select,
}: {
  row: Row
  current?: Selection
  select: (s: Selection) => void
}) {
  const proposal = row.proposal!
  const [errors, set] = useState<Record<string, string>>({})
  const [action, choose] = useState(current ? String(current.item_id ?? "new") : "")
  const prior = { ...proposal, ...current?.corrections }
  function submit(e: SubmitEvent<HTMLFormElement>) {
    e.preventDefault()
    const corrections: Selection["corrections"] = {}
    const problems: Record<string, string> = {}
    for (const [key, value] of new FormData(e.currentTarget)) {
      const raw = String(value).trim()
      if (key === "name" && !raw) problems[key] = "Enter a food name."
      if (key === "barcode" && raw && barcodeError(raw)) problems[key] = "Check the barcode."
      if (["barcode", "name", "image_url"].includes(key)) {
        corrections[key] = raw || null
        continue
      }
      if (!raw) {
        corrections[key] = null
        continue
      }
      const number = Number(raw.replace(",", "."))
      const net = key.startsWith("package")
      if (
        !/^\d{1,7}([.,]\d{1,2})?$/.test(raw) ||
        (net
          ? number <= 0 || (key === "package_count" && !Number.isInteger(number))
          : number > (key.startsWith("calories_per_") ? 999.99 : 100))
      )
        problems[key] = "Check the amount and use up to two decimals."
      corrections[key] = number
    }
    set(problems)
    if (action && !Object.keys(problems).length)
      select({
        id: row.id,
        revision: row.revision,
        ...(action === "new" ? {} : { item_id: Number(action) }),
        corrections,
      })
  }
  return (
    <form className="stack" onSubmit={submit}>
      <label className="field">
        Action
        <select required value={action} onChange={(e) => choose(e.target.value)}>
          <option value="">Choose how to import</option>
          {current?.item_id && !row.evidence?.candidates.some((c) => c.id === current.item_id) && (
            <option value={current.item_id}>Link selected food #{current.item_id}</option>
          )}
          {(!row.linked_item_id || (current && !current.item_id)) && (
            <option value="new">Create a new food</option>
          )}
          {row.evidence?.candidates.map((c) => (
            <option key={c.id} value={c.id}>
              {row.linked_item_id === c.id ? "Update store price" : "Link listing"} · {c.name}
            </option>
          ))}
        </select>
      </label>
      {action && (
        <>
          {action === "new" ? (
            <>
              <Field
                name="name"
                label="Catalog name"
                required
                maxLength={191}
                defaultValue={prior.name}
                error={errors.name}
              />
              <Field
                name="image_url"
                label="Image URL"
                type="url"
                defaultValue={prior.image_url ?? ""}
                maxLength={2048}
              />
            </>
          ) : (
            <small>
              The existing food label will stay unchanged. Only the store listing and observed price
              will be updated.
            </small>
          )}
          <Field
            name="barcode"
            label="Barcode"
            defaultValue={prior.barcode ?? ""}
            error={errors.barcode}
          />
          <div className="pair">
            {(["package_weight_grams", "package_volume_ml", "package_count"] as const).map(
              (key, i) => (
                <Field
                  key={key}
                  name={key}
                  inputMode="decimal"
                  label={["Weight (g)", "Volume (ml)", "Count"][i]!}
                  defaultValue={prior[key] ?? ""}
                  error={errors[key]}
                />
              ),
            )}
          </div>
          {action === "new" && proposal.unverified_label && (
            <p>
              These nutrition values need a unit. Check the package in Review nutrition after
              publishing.
            </p>
          )}
          {action === "new" && !proposal.unverified_label && (
            <>
              <h3>Nutrition per 100 {labelUnit(proposal)}</h3>
              <div className="pair">
                {keys.map((k) => {
                  const key = `${k}_per_100${labelUnit(proposal)}` as const
                  return (
                    <Field
                      key={k}
                      name={key}
                      inputMode="decimal"
                      label={names[k] + (k === "calories" ? " (kcal)" : " (g)")}
                      defaultValue={prior[key] ?? ""}
                      error={errors[key]}
                    />
                  )
                })}
              </div>
            </>
          )}
          <Button type="submit">Select for import</Button>
        </>
      )}
    </form>
  )
}
