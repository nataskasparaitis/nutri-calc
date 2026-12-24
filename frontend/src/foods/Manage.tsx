import { useRef, useState, type SubmitEvent } from "react"
import { cache, useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { Button, Field, Confirm, Unsaved } from "../ui/controls"
import { keys, names } from "../diary/model"
import { attributes } from "./attributes"
import type { Food } from "./food"
type Go = (path: string) => void
export function FoodEditor({ food, go }: { food?: Food; go: Go }) {
  const [errors, setErrors] = useState<Record<string, string>>({})
  const [dirty, setDirty] = useState(false)
  const saved = useRef(false)
  const request = useWrite<{ item: Food }>(
    food ? "items/" + food.id : "items",
    food ? "PATCH" : "POST",
    ({ item }) => {
      saved.current = true
      void cache.invalidateQueries()
      go("/" + item.id)
    },
  )
  function submit(e: SubmitEvent<HTMLFormElement>) {
    e.preventDefault()
    if (request.isPending) return
    const { errors, fields } = attributes(new FormData(e.currentTarget))
    setErrors(errors)
    if (!Object.keys(errors).length) request.mutate(fields)
  }
  function props(key: keyof Food) {
    return {
      name: key,
      defaultValue: food?.[key] ?? "",
      error: errors[key] ?? request.error?.field(key),
    }
  }
  return (
    <form className="stack" onSubmit={submit} onChange={() => setDirty(true)}>
      <Unsaved dirty={dirty} bypass={saved} />
      <h2>{food ? "Edit food" : "Create food"}</h2>
      <Field label="Food name" required maxLength={191} {...props("name")} />
      <Field
        label="Image URL (optional)"
        type="url"
        maxLength={2048}
        {...props("image_url")}
        hint="Only HTTPS images can be displayed."
      />
      <Field label="Barcode (optional)" inputMode="numeric" maxLength={14} {...props("barcode")} />
      <h3>Serving size</h3>
      <p className="muted small">
        Enter both fields or leave both blank. Use the weight in grams, never the volume in ml.
      </p>
      <div className="pair">
        <Field
          label="Serving name"
          required={!!food?.serving_name}
          maxLength={60}
          {...props("serving_name")}
        />
        <Field
          label="Serving weight (g)"
          required={!!food?.serving_name}
          inputMode="decimal"
          {...props("serving_grams")}
        />
      </div>
      <h3>Nutrition per 100 g</h3>
      <p className="small muted">
        Leave a field blank if the label does not list it. Enter 0 only for a known zero. Clearing a
        value marks it unknown.
      </p>
      <div className="pair">
        {keys.map((k) => (
          <Field
            key={k}
            placeholder="Unknown"
            label={names[k] + (k === "calories" ? " (kcal)" : " (g)")}
            inputMode="decimal"
            {...props(`${k}_per_100g`)}
          />
        ))}
      </div>
      {Object.keys(errors).length > 0 && (
        <p role="alert" className="error">
          Correct the marked fields before saving.
        </p>
      )}
      <Failure error={request.error} />
      <Button type="submit" disabled={request.isPending || request.error?.uncertain}>
        Save food
      </Button>
    </form>
  )
}
export function Manage({ food, go }: { food: Food; go: Go }) {
  const [confirm, set] = useState(false)
  const request = useWrite<void>("items/" + food.id, "DELETE", () => {
    void cache.invalidateQueries()
    go("")
  })
  return (
    <div className="row wrap">
      <Button className="soft" onClick={() => go("/" + food.id + "/edit")}>
        Edit food
      </Button>
      <Button className="plain" onClick={() => set(true)}>
        Retire food
      </Button>
      {confirm && (
        <Confirm
          title={"Retire " + food.name + "?"}
          action="Retire"
          busy={request.isPending}
          cancel={() => set(false)}
          confirm={() => request.mutate(undefined)}
        >
          <p>
            This removes the food from search and favorites. Previously logged portions stay in your
            diary.
          </p>
          <Failure error={request.error} />
        </Confirm>
      )}
    </div>
  )
}
