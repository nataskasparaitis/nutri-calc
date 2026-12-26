import { Scale, Plus } from "lucide-react"
import { RecipeCost } from "./RecipeCost"
import { missing } from "../diary/model"
import { useState } from "react"
import { Link, useLocation } from "react-router-dom"
import { cache, useRead, useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Button, Loading, Field, Dialog } from "../ui/controls"
import { LabelValues } from "../foods/Preview"
import { EstimateSource } from "../foods/EstimateSource"
import { positive } from "../foods/food"
import { Log } from "../diary/Log"
import type { Nutrition } from "../diary/model"
import type { Recipe } from "./model"

export type BatchData = {
  batch?: import("../diary/recipePortion").RecipeBatch
  weight_grams: number
  total: Nutrition
  per_100g: Nutrition | null
}
type Props = { recipe: Recipe; path: string }
function BatchEditor({ recipe, path, close }: Props & { close: () => void }) {
  const { id } = useAccount()
  const [weight, setWeight] = useState(String(recipe.cooked_weight_grams ?? ""))
  const [name, setName] = useState(recipe.serving_name ?? "")
  const [grams, setGrams] = useState(String(recipe.serving_grams ?? ""))
  const save = useWrite(path, "PATCH", () => {
    close()
    void cache.invalidateQueries({ queryKey: [id] })
  })
  const cooked = positive(weight.trim())
  const serving = positive(grams.trim())
  const paired = !!(name.trim() && serving)
  const valid = (!weight.trim() || !!cooked) && (paired || (!name.trim() && !grams.trim()))
  return (
    <Dialog
      title="Batch and serving"
      close={() => {
        if (!save.isPending) close()
      }}
    >
      <form
        className="stack"
        onSubmit={(e) => {
          e.preventDefault()
          if (valid && !save.isPending)
            save.mutate({
              cooked_weight_grams: cooked,
              serving_name: paired ? name.trim() : null,
              serving_grams: serving,
            })
        }}
      >
        <Field
          label="Cooked weight (g)"
          value={weight}
          inputMode="decimal"
          hint="Weigh the food after cooking, without the dish. This sets the weight for portions and per 100 g values. Leave blank to use the ingredient weights."
          onChange={(e) => setWeight(e.target.value)}
        />
        <Field
          label="Serving name"
          value={name}
          maxLength={60}
          placeholder="Bowl"
          onChange={(e) => setName(e.target.value)}
        />
        <Field
          label="Weight per serving (g)"
          value={grams}
          inputMode="decimal"
          placeholder="250"
          hint="For example, one bowl weighs 250 g. Set both fields to log by the bowl."
          onChange={(e) => setGrams(e.target.value)}
        />
        {recipe.serving_grams && (
          <Button
            className="plain"
            type="button"
            disabled={!name && !grams}
            onClick={() => {
              setName("")
              setGrams("")
            }}
          >
            Remove serving
          </Button>
        )}
        {!valid && (
          <p role="alert">
            Use positive weights with up to two decimals. A serving needs both a name and a weight.
          </p>
        )}
        <Failure error={save.error} />
        <Button type="submit" disabled={!valid || save.isPending}>
          Save batch
        </Button>
      </form>
    </Dialog>
  )
}

function useBatch(path: string) {
  const { id } = useAccount()
  return useRead<BatchData>(id, path + "/nutrition")
}
function ready(data: BatchData) {
  return !!data.per_100g && Object.values(data.total).some((v) => v != null)
}
export function LogPortionLink({ path }: { path: string }) {
  const { data, error } = useBatch(path)
  const { pathname, search } = useLocation()
  const params = new URLSearchParams(search)
  params.set("log", "1")
  if (error || !data || !ready(data)) return null
  return (
    <Link className="btn" to={pathname + "?" + params}>
      <Plus aria-hidden="true" size={18} />
      Log portion
    </Link>
  )
}

export function Batch({ recipe, path }: Props) {
  const [edit, show] = useState(false)
  const logging = new URLSearchParams(useLocation().search).get("log") === "1"
  const result = useBatch(path)
  const data = result.data
  return (
    <section className="card stack">
      {!logging && (
        <div className="row wrap spread">
          <h2>Batch nutrition</h2>
          <Button icon={Scale} className="soft" onClick={() => show(true)}>
            Batch and serving
          </Button>
        </div>
      )}
      {edit && <BatchEditor recipe={recipe} path={path} close={() => show(false)} />}
      {result.error ? (
        <Failure error={result.error} retry={result.refetch} />
      ) : !data ? (
        <Loading />
      ) : !ready(data) ? (
        <p>Nutrition is unavailable until you add ingredients with label values.</p>
      ) : (
        <>
          {!logging && (
            <p>
              {data.weight_grams} g ·{" "}
              {recipe.cooked_weight_grams ? "Cooked weight" : "Sum of ingredient weights"}
              {recipe.serving_name &&
                " · 1 " + recipe.serving_name + " = " + recipe.serving_grams + " g"}
            </p>
          )}

          {logging ? (
            <Log food={recipe} batch={data} />
          ) : (
            <>
              <RecipeCost id={recipe.id} />
              <h3>Whole recipe</h3>
              {missing(data.total) && (
                <p className="missing">
                  Ingredient labels are missing {missing(data.total)}. Those values are unknown for
                  the batch and portions.
                </p>
              )}
              <LabelValues values={data.total} />
              {data.batch?.ingredients.map(
                (line) =>
                  line.estimate && <EstimateSource key={line.item_id} source={line.estimate} />,
              )}
              <h3>Per 100 g</h3>
              <LabelValues values={data.per_100g} />
            </>
          )}
        </>
      )}
    </section>
  )
}
