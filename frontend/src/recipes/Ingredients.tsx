import { Plus } from "lucide-react"
import { Link, useLocation, useNavigate } from "react-router-dom"
import { RowActions } from "../ui/RowActions"
import type { Filters } from "../foods/filters"
import { recipeReturn, type RecipeOrigin } from "../foods/origin"
import { recipesPath } from "./model"
import { diaryQuery, type AmountDraft } from "../diary/portion"
import { portionLabel } from "../diary/portionLabel"
import { useState } from "react"
import { cache, useRead, useWrite, type Page } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Button, Dialog, Loading } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { servingQuantity } from "../foods/servings"
import { labelUnit, perHundred, type Food } from "../foods/food"
import { AmountFields } from "../diary/AmountFields"
import {
  ingredientAmount,
  ingredientDraft,
  servingChanged,
  type IngredientAmount,
} from "./ingredientAmount"
import { SearchList } from "../foods/SearchList"
import { FoodPhoto } from "../foods/FoodPhoto"
import "./recipes.css"

type Ingredient = { id: number; item: Food } & IngredientAmount
type Data = { recipe_items: Ingredient[]; pagination: Page }
type Choice = { item: Food; line?: Ingredient; removing?: boolean }

export function Ingredients({ recipeId }: { recipeId: number }) {
  const { id } = useAccount()
  const navigate = useNavigate()
  const { search, state } = useLocation()
  const restored = state?.owner === id ? state : undefined
  const [page, select] = useState<number>(restored?.page ?? 1)
  const [picking, setPicker] = useState<Filters | undefined>(restored?.picker)
  const [choice, choose] = useState<Choice>()
  const base = recipesPath(id) + "/" + recipeId + "/recipe_items"
  const result = useRead<Data>(id, base + "?page=" + page)
  function close() {
    choose(undefined)
    setPicker(undefined)
    if (restored?.picker) void navigate({ search }, { replace: true, state: { owner: id, page } })
  }
  const lines = result.data?.recipe_items ?? []
  const origin: RecipeOrigin = { kind: "recipe", id: recipeId, search, page }
  return (
    <section className="card stack">
      <div className="row wrap spread">
        <h2>Ingredients</h2>
        <Button
          className={result.data?.pagination.total_entries ? "soft" : ""}
          icon={Plus}
          onClick={() => setPicker({ text: "", page: 1 })}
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
            <p>Add foods and their raw weights or volumes to calculate nutrition.</p>
          )}
          {lines.map((line) => (
            <div key={line.id} className="action-row recipe-ingredient">
              <Link
                className="row"
                to={"/foods/" + line.item.id + diaryQuery(search)}
                state={{ owner: id, origin }}
              >
                <FoodPhoto source={line.item.image_url} size="diary" />
                <div>
                  <strong>{line.item.name}</strong>
                  <br />
                  {portionLabel(line)}
                </div>
              </Link>
              <RowActions
                name={line.item.name}
                edit={() => choose({ item: line.item, line })}
                remove={() => choose({ item: line.item, line, removing: true })}
              />
            </div>
          ))}
          <Pager page={result.data.pagination} select={select} />
        </>
      )}
      {choice && (
        <IngredientForm
          {...choice}
          path={base}
          close={close}
          done={(result) => {
            if (result === "removed" && page > 1 && lines.length === 1) select(page - 1)
            close()
            if (result !== "unchanged") void cache.invalidateQueries({ queryKey: [id] })
          }}
        />
      )}
      {picking && (
        <Dialog title="Choose an ingredient" close={close}>
          <SearchList
            active
            initial={picking}
            choose={(itemId, _, picker) =>
              void navigate("/foods/" + itemId + diaryQuery(search), {
                state: {
                  owner: id,
                  origin: {
                    ...origin,
                    picker,
                    multiplePages: (result.data?.pagination.total_pages ?? 0) > 1,
                  },
                },
              })
            }
          />
        </Dialog>
      )}
    </section>
  )
}

// Only a food opened from this account's ingredient picker gets this action.
export function PickIngredient({ origin, item }: { origin: RecipeOrigin; item: Food }) {
  const { id } = useAccount()
  const navigate = useNavigate()
  const [open, show] = useState(false)
  const base = recipesPath(id) + "/" + origin.id + "/recipe_items"
  // Reuse a complete cached recipe. Larger recipes need a lookup across all pages.
  const query = origin.multiplePages ? "?item_id=" + item.id : "?page=1"
  const result = useRead<Data>(id, base + query)
  const line = result.data?.recipe_items.find((row) => row.item.id === item.id)
  if (result.error) return <Failure error={result.error} retry={result.refetch} />
  return (
    <>
      <Button icon={Plus} disabled={!result.data} onClick={() => show(true)}>
        {line ? "Edit ingredient" : "Add ingredient"}
      </Button>
      {open && (
        <IngredientForm
          item={item}
          line={line}
          path={base}
          close={() => show(false)}
          done={(result) => {
            if (result !== "unchanged")
              void cache.invalidateQueries({ queryKey: [id], refetchType: "none" })
            void navigate(recipeReturn(origin), {
              replace: true,
              state: { owner: id, page: origin.page },
            })
          }}
        />
      )}
    </>
  )
}

function IngredientForm({
  path,
  item,
  line,
  close,
  done,
  removing = false,
}: Choice & {
  path: string
  close: () => void
  done: (result: "refresh" | "removed" | "unchanged") => void
}) {
  const volumeLabel =
    labelUnit(item) === "ml" &&
    (!!item.serving_millilitres || Object.values(perHundred(item)).some((value) => value != null))
  const [draft, setDraft] = useState<AmountDraft>(() => ingredientDraft(item, volumeLabel, line))
  const url = path + (line ? "/" + line.id : "")
  const save = useWrite(url, line ? "PATCH" : "POST", () => done("refresh"))
  const remove = useWrite(url, "DELETE", () => done("removed"))
  const selection = ingredientAmount(draft, item, line)
  const servings = draft.unit === "servings"
  const volume = draft.unit === "millilitres" || (servings && !!item.serving_millilitres)
  const unit = volume ? "ml" : "g"
  const error =
    !draft.quantity || selection
      ? undefined
      : servings
        ? "Choose a positive count that gives an amount up to 99,999.99 " +
          unit +
          " with at most two decimals."
        : "Use a positive amount with up to two decimals."
  const busy = save.isPending || remove.isPending
  const unchanged = selection?.unchanged
  const changedServing = servingChanged(item, line)
  return (
    <Dialog
      title={removing ? "Remove ingredient?" : line ? "Edit ingredient" : "Add ingredient"}
      close={() => {
        if (!busy) close()
      }}
    >
      <div className="row ingredient-summary">
        <FoodPhoto size="medium" source={item.image_url} />
        <strong>{item.name}</strong>
      </div>
      {!removing && line && changedServing && (
        <p role="status">
          Saved as {portionLabel(line)}. This serving has changed. Keep the saved amount or choose a
          current measure.
        </p>
      )}
      {!removing &&
        !volume &&
        labelUnit(item) === "ml" &&
        !(item.package_weight_grams && item.package_volume_ml) && (
          <p role="status">
            This label uses millilitres. To calculate nutrition in grams, the food needs both net
            weight and volume for the same pack.
          </p>
        )}
      {removing ? (
        <div className="row wrap">
          <Button className="soft" disabled={busy} onClick={close}>
            Cancel
          </Button>
          <Button className="danger" disabled={busy} onClick={() => remove.mutate(undefined)}>
            Remove
          </Button>
          <Failure error={remove.error} />
        </div>
      ) : (
        <form
          className="stack portion-form ingredient-form"
          onSubmit={(e) => {
            e.preventDefault()
            if (!selection || busy) return
            if (unchanged) return done(save.error?.uncertain ? "refresh" : "unchanged")
            save.mutate({ ...selection.body, ...(!line && { item_id: item.id }) })
          }}
        >
          <fieldset disabled={busy} className="stack">
            <legend className="sr">Ingredient amount</legend>
            {volumeLabel && !item.serving_millilitres && (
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
              serving={item}
              allowWeight={!!item.serving_millilitres}
              error={error}
            />
            {servings && (
              <small role="status">
                {selection ? (
                  <>
                    {draft.quantity} × {servingQuantity(item, draft.servingName)} {unit} ={" "}
                    <strong>
                      {selection.amount} {unit}
                    </strong>
                    {unchanged && !save.error?.uncertain && " · Already saved"}
                  </>
                ) : (
                  <>
                    1 × {draft.servingName ?? item.serving_name} ={" "}
                    {servingQuantity(item, draft.servingName)} {unit}
                  </>
                )}
              </small>
            )}
            {!servings && line && !changedServing && !save.error?.uncertain && (
              <small role="status">
                {unchanged
                  ? "Already saved as " + portionLabel(line) + "."
                  : "Currently in recipe · " + portionLabel(line)}
              </small>
            )}
          </fieldset>
          {save.error?.field("item_id") ? (
            <p role="alert">Already in this recipe. Edit its weight in the ingredient list.</p>
          ) : (
            <Failure error={save.error} />
          )}
          <Button disabled={!selection || busy} type="submit">
            {unchanged ? "Done" : "Save ingredient"}
          </Button>
        </form>
      )}
    </Dialog>
  )
}
