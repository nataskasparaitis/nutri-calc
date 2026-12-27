import { Plus } from "lucide-react"
import { useState } from "react"
import { cache, useRead, useWrite, type Page } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Button, Dialog, Loading } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { servingWeight } from "../foods/servings"
import { labelUnit, perHundred, type Food } from "../foods/food"
import { AmountFields } from "../diary/AmountFields"
import { defaultAmount, portionQuantity, type AmountDraft } from "../diary/portion"
import { SearchList } from "../foods/FoodPicker"
import { FoodPhoto } from "../foods/FoodPhoto"
import "./recipes.css"

type Ingredient = { id: number; item: Food; grams?: number; millilitres?: number }
type Data = { recipe_items: Ingredient[]; pagination: Page }
type Choice = { item: Food; line?: Ingredient }

export function Ingredients({ path }: { path: string }) {
  const { id } = useAccount()
  const [page, select] = useState(1)
  const [picking, setPicker] = useState(false)
  const [choice, choose] = useState<Choice>()
  const base = path + "/recipe_items"
  const result = useRead<Data>(id, base + "?page=" + page)
  function close() {
    choose(undefined)
    setPicker(false)
  }
  const lines = result.data?.recipe_items ?? []
  return (
    <section className="card stack">
      <div className="row wrap spread">
        <h2>Ingredients</h2>
        <Button
          className={result.data?.pagination.total_entries ? "soft" : ""}
          icon={Plus}
          onClick={() => setPicker(true)}
        >
          Add ingredient
        </Button>
      </div>
      {result.isPending ? (
        <Loading />
      ) : result.error ? (
        <Failure error={result.error} retry={result.refetch} />
      ) : (
        <>
          {!result.data.pagination.total_entries && (
            <p>Add foods and their raw weights to calculate nutrition.</p>
          )}
          {lines.map((line) => (
            <div key={line.id} className="row spread recipe-ingredient">
              <div className="row">
                <FoodPhoto source={line.item.image_url} size="diary" />
                <div>
                  <strong>{line.item.name}</strong>
                  <br />
                  {line.millilitres != null ? line.millilitres + " ml" : line.grams + " g"}
                </div>
              </div>
              <Button
                className="soft"
                aria-label={"Edit " + line.item.name}
                onClick={() => choose({ item: line.item, line })}
              >
                Edit
              </Button>
            </div>
          ))}
          <Pager page={result.data.pagination} select={select} />
        </>
      )}
      {choice ? (
        <IngredientForm
          {...choice}
          path={base}
          close={close}
          done={(removed) => {
            if (removed && page > 1 && lines.length === 1) select(page - 1)
            close()
            void cache.invalidateQueries({ queryKey: [id] })
          }}
        />
      ) : (
        picking && (
          <Dialog title="Choose an ingredient" close={close}>
            <SearchList
              active
              choose={(itemId, item) =>
                choose({ item, line: lines.find((l) => l.item.id === itemId) })
              }
            />
          </Dialog>
        )
      )}
    </section>
  )
}

function IngredientForm({
  path,
  item,
  line,
  close,
  done,
}: Choice & { path: string; close: () => void; done: (removed: boolean) => void }) {
  const volumeLabel =
    labelUnit(item) === "ml" && Object.values(perHundred(item)).some((value) => value != null)
  const [draft, setDraft] = useState<AmountDraft>({
    unit: (line ? line.millilitres != null : volumeLabel) ? "millilitres" : "grams",
    quantity: line ? String(line.millilitres ?? line.grams) : defaultAmount,
  })
  const [confirm, ask] = useState(false)
  const url = path + (line ? "/" + line.id : "")
  const save = useWrite(url, line ? "PATCH" : "POST", () => done(false))
  const remove = useWrite(url, "DELETE", () => done(true))
  const grams = portionQuantity(draft, item)
  const servings = draft.unit === "servings"
  const error =
    !draft.quantity || grams
      ? undefined
      : servings
        ? "Choose a positive count that gives a weight up to 99,999.99 g with at most two decimals."
        : "Use a positive amount with up to two decimals."
  const busy = save.isPending || remove.isPending
  const volume = draft.unit === "millilitres"
  const valid = !!grams && !busy && (volume ? line?.millilitres : line?.grams) !== grams
  return (
    <Dialog
      title={confirm ? "Remove ingredient?" : line ? "Edit ingredient" : "Add ingredient"}
      close={() => {
        if (!busy) close()
      }}
    >
      <p>{item.name}</p>
      {!volume &&
        labelUnit(item) === "ml" &&
        !(item.package_weight_grams && item.package_volume_ml) && (
          <p role="status">
            This label uses millilitres. To calculate nutrition in grams, the food needs both net
            weight and volume for the same pack.
          </p>
        )}
      {confirm ? (
        <div className="row wrap">
          <Button className="soft" disabled={busy} onClick={() => ask(false)}>
            Cancel
          </Button>
          <Button className="danger" disabled={busy} onClick={() => remove.mutate(undefined)}>
            Remove
          </Button>
          <Failure error={remove.error} />
        </div>
      ) : (
        <form
          className="stack portion-form"
          onSubmit={(e) => {
            e.preventDefault()
            if (valid)
              save.mutate({
                ...(volume ? { millilitres: grams } : { grams }),
                ...(!line && { item_id: item.id }),
              })
          }}
        >
          <fieldset disabled={busy} className="stack">
            <legend className="sr">Ingredient amount</legend>
            {volumeLabel && !confirm && (
              <label className="field">
                Ingredient unit
                <select
                  value={volume ? "ml" : "g"}
                  onChange={(e) =>
                    setDraft({
                      unit: e.target.value === "ml" ? "millilitres" : "grams",
                      quantity: "",
                    })
                  }
                >
                  <option value="ml">Millilitres (ml)</option>
                  <option value="g">Grams (g)</option>
                </select>
              </label>
            )}
            <AmountFields
              draft={draft}
              update={setDraft}
              editing={!!line}
              weightLabel="Ingredient weight (g)"
              pack={volume ? item.package_volume_ml : item.package_weight_grams}
              serving={volume ? undefined : item}
              error={error}
            />
            {servings && (
              <small role="status">
                {grams ? (
                  <>
                    {draft.quantity} × {servingWeight(item, draft.servingName)} g ={" "}
                    <strong>{grams} g</strong>
                  </>
                ) : (
                  <>
                    1 × {draft.servingName ?? item.serving_name} ={" "}
                    {servingWeight(item, draft.servingName)} g
                  </>
                )}
              </small>
            )}
          </fieldset>
          {save.error?.field("item_id") ? (
            <p role="alert">Already in this recipe. Edit its weight in the ingredient list.</p>
          ) : (
            <Failure error={save.error} />
          )}
          <Button disabled={!valid} type="submit">
            Save ingredient
          </Button>
          {line && (
            <Button disabled={busy} className="plain" onClick={() => ask(true)}>
              Remove ingredient
            </Button>
          )}
        </form>
      )}
    </Dialog>
  )
}
