import { FoodPhoto } from "./FoodPhoto"
import { ServingFields } from "./ServingFields"
import { foodCategories } from "./categories"
import { Pencil, Archive, Tags } from "lucide-react"
import { StoreEditor } from "../prices/StoreEditor"
import { useLocation } from "react-router-dom"
import { useAccount } from "../auth/session"
import { useEffect, useRef, useState, type SubmitEvent } from "react"
import { cache, useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { Button, Field, Confirm, Unsaved } from "../ui/controls"
import { keys, names } from "../diary/model"
import { attributes } from "./attributes"
import { labelUnit, type Food } from "./food"
type Go = (path: string) => void
export function FoodEditor({ food, go }: { food?: Food; go: Go }) {
  const { state } = useLocation()
  const user = useAccount()
  const draft: Partial<Food> | undefined =
    !food && state?.owner === user.id ? state.draft : undefined
  const [category, setCategory] = useState(food?.category ?? "")
  const menu = category === "restaurants"
  const weighed = menu && food?.menu_basis === "grams"
  const [unit, setUnit] = useState<"ml" | "g">(labelUnit(food ?? draft ?? {}))
  const [photo, setPhoto] = useState(food?.image_url ?? draft?.image_url)
  const [errors, setErrors] = useState<Record<string, string>>({})
  const [dirty, setDirty] = useState(false)
  const saved = useRef(false)
  const form = useRef<HTMLFormElement>(null)
  const request = useWrite<{ item: Food }>(
    food ? "items/" + food.id : "items",
    food ? "PATCH" : "POST",
    ({ item }) => {
      saved.current = true
      // Reopening the editor immediately must use the saved sizes, even during a list refresh.
      const key = [user.id, "items/" + item.id]
      void cache.cancelQueries({ queryKey: key, exact: true })
      cache.setQueryData(key, { item })
      void cache.invalidateQueries({
        queryKey: [user.id],
        predicate: (query) => query.queryKey[1] !== key[1],
      })
      go("/" + item.id + "/manage")
    },
  )
  useEffect(() => {
    if (Object.keys(errors).length || request.error)
      form.current?.querySelector<HTMLInputElement>('input[aria-invalid="true"]:enabled')?.focus()
  }, [errors, request.error])
  function submit(e: SubmitEvent<HTMLFormElement>) {
    e.preventDefault()
    if (request.isPending || request.error?.uncertain) return
    const { errors, fields } = attributes(new FormData(e.currentTarget))
    setErrors(errors)
    if (!Object.keys(errors).length) request.mutate(fields)
  }
  function props(
    key: Exclude<
      keyof Food,
      "nutrition_estimate" | "serving_sizes" | "menu_estimate" | "menu_choices" | "menu_assortment"
    >,
  ) {
    return {
      name: key,
      defaultValue: food?.[key] ?? draft?.[key] ?? "",
      error: errors[key] ?? request.error?.field(key),
    }
  }
  return (
    <form ref={form} className="card stack" onSubmit={submit} onChange={() => setDirty(true)}>
      <Unsaved dirty={dirty} bypass={saved} />
      <h1>{food ? "Edit food" : "Create food"}</h1>
      {draft && <p>Verify the package details and label basis before saving.</p>}
      {food?.nutrition_estimate && (
        <p>
          These values are estimates. To replace them with a verified label, clear all nutrient
          fields and save before entering the label.
        </p>
      )}
      {photo && <FoodPhoto size="medium" source={photo} />}
      <Field label="Food name" required maxLength={191} {...props("name")} />
      <div className="field">
        <label htmlFor="food-category">Category</label>
        <select
          id="food-category"
          name="category"
          value={category}
          onChange={(event) => setCategory(event.target.value)}
        >
          {!food && <option value="">Choose automatically from name</option>}
          {Object.entries(foodCategories).map(([key, [label]]) => (
            <option
              key={key}
              value={key}
              disabled={!!food && (key === "restaurants") !== !!food.restaurant}
            >
              {label}
            </option>
          ))}
        </select>
      </div>
      {menu ? (
        <Field label="Restaurant" required maxLength={80} {...props("restaurant")} />
      ) : (
        <>
          <div className="pair">
            <Field
              label="Net weight (g)"
              hint="The entire pack without packaging. Leave blank if unknown."
              inputMode="decimal"
              {...props("package_weight_grams")}
            />
            <Field
              label="Barcode (optional)"
              inputMode="numeric"
              maxLength={14}
              {...props("barcode")}
            />
          </div>
          <Field
            label="Net volume (ml)"
            hint="Use the volume printed on the same pack. Leave blank if unknown."
            inputMode="decimal"
            {...props("package_volume_ml")}
          />
          <div className="row wrap spread">
            <h2>Nutrition per 100 {unit}</h2>
            <label>
              Label basis
              <select
                value={unit}
                name="label_unit"
                onChange={(event) => setUnit(event.target.value === "ml" ? "ml" : "g")}
              >
                <option value="g">Per 100 g</option>
                <option value="ml">Per 100 ml</option>
              </select>
            </label>
          </div>
          <p className="small muted">
            Use the amounts for 100 {unit} printed on the label. Leave a field blank if the label
            does not list it. Enter 0 only for a known zero. Clearing a value marks it unknown.
          </p>
        </>
      )}
      {menu && (
        <>
          {weighed && <input type="hidden" name="label_unit" value="g" />}
          <h2>Nutrition per {weighed ? "100 g" : "portion"}</h2>
          <p className="small muted">
            Enter the values for {weighed ? "100 g" : "one menu item"}. Include its size in the name
            and leave unpublished values blank.
          </p>
        </>
      )}
      <div className="pair label-nutrients">
        {keys.map((k) => (
          <Field
            key={k + (menu ? "portion" : unit)}
            placeholder="Unknown"
            label={names[k] + (k === "calories" ? " (kcal)" : " (g)")}
            inputMode="decimal"
            {...props(menu && !weighed ? `${k}_per_portion` : `${k}_per_100${unit}`)}
          />
        ))}
      </div>
      {!menu && (
        <ServingFields
          key={unit}
          unit={unit}
          food={food ?? draft}
          errors={errors}
          changed={() => {
            setDirty(true)
            setErrors({})
          }}
        />
      )}
      <Field
        label="Image URL (optional)"
        type="url"
        maxLength={2048}
        {...props("image_url")}
        onBlur={(event) => setPhoto(event.currentTarget.value.trim())}
        hint="Only HTTPS images can be displayed."
      />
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
  const account = useAccount()
  const [prices, show] = useState(false)
  const [confirm, set] = useState(false)
  const request = useWrite<void>("items/" + food.id, "DELETE", () => {
    void cache.invalidateQueries()
    go("")
  })
  return (
    <div className="row wrap">
      <Button icon={Pencil} className="soft" onClick={() => go("/" + food.id + "/edit")}>
        Edit food
      </Button>
      <Button icon={Archive} className="plain" onClick={() => set(true)}>
        Retire food
      </Button>
      {account.admin && !food.restaurant && (
        <Button icon={Tags} className="soft" onClick={() => show(true)}>
          Store prices
        </Button>
      )}
      {account.admin && prices && <StoreEditor id={food.id} close={() => show(false)} />}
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
