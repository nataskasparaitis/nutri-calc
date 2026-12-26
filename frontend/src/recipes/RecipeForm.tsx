import { recipeCategories } from "./categories"
import { Visibility } from "./Sharing"
import { useState } from "react"
import { cache, useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { Button, Dialog, Field } from "../ui/controls"
import { useAccount } from "../auth/session"
import { recipesPath, type Recipe } from "./model"

type Props = {
  recipe?: Pick<Recipe, "name" | "id" | "description" | "category"> &
    Partial<Pick<Recipe, "visibility">>
  copy?: boolean | "public"
  close: () => void
  saved: (id: number) => void
}
export function RecipeForm({ recipe, copy, close, saved }: Props) {
  const user = useAccount()
  const start = recipe?.name ?? ""
  const [name, set] = useState(copy === true ? "" : start)
  const [category, setCategory] = useState(recipe?.category ?? "")
  const [description, describe] = useState(recipe?.description ?? "")
  const [visibility, setVisibility] = useState<Recipe["visibility"]>(
    copy ? "private" : (recipe?.visibility ?? "private"),
  )
  const changed =
    !copy &&
    (category !== (recipe?.category ?? "") ||
      description.trim() !== (recipe?.description ?? "") ||
      visibility !== (recipe?.visibility ?? "private"))
  const edit = recipe && !copy
  const path = recipesPath(user.id) + (recipe ? "/" + recipe.id : "") + (copy ? "/duplicate" : "")
  const request = useWrite<{ recipe: Recipe }>(path, edit ? "PATCH" : "POST", ({ recipe }) => {
    void cache.invalidateQueries({ queryKey: [user.id] })
    saved(recipe.id)
  })
  return (
    <Dialog
      title={copy ? "Duplicate recipe" : edit ? "Edit recipe" : "New recipe"}
      close={() => {
        if (!request.isPending) close()
      }}
    >
      <form
        className="stack"
        onSubmit={(e) => {
          e.preventDefault()
          if (!request.isPending && name.trim())
            request.mutate({
              name: name.trim(),
              ...(!copy && { visibility }),
              ...(!copy && category !== (recipe?.category ?? "") && { category: category || null }),
              ...(changed && { description: description.trim() || null }),
            })
        }}
      >
        {copy === "public" ? (
          <p>This creates a private recipe in your library. Choose your portion next.</p>
        ) : (
          copy && (
            <p>Give your private copy of {start} a new name. Ingredients will be copied too.</p>
          )
        )}
        <Field
          label="Recipe name"
          maxLength={191}
          required
          value={name}
          onChange={(e) => {
            set(e.target.value)
            request.reset()
          }}
          disabled={request.isPending}
          error={request.error?.field("name")}
        />
        {!copy && (
          <label className="field">
            Description (optional)
            <textarea
              rows={4}
              maxLength={5000}
              value={description}
              disabled={request.isPending}
              onChange={(e) => describe(e.target.value)}
            />
          </label>
        )}
        {!copy && (
          <label className="field">
            Category (optional)
            <select
              value={category}
              disabled={request.isPending}
              onChange={(e) => setCategory(e.target.value)}
            >
              <option value="">No category</option>
              {Object.entries(recipeCategories).map(([key, [label]]) => (
                <option key={key} value={key}>
                  {label}
                </option>
              ))}
            </select>
          </label>
        )}
        {!copy && (
          <Visibility
            value={visibility}
            disabled={request.isPending}
            change={setVisibility}
            published={recipe?.visibility === "public"}
          />
        )}
        <Failure error={request.error} />
        <Button
          type="submit"
          disabled={
            !name.trim() ||
            (copy !== "public" && name.trim() === start && !changed) ||
            request.isPending
          }
        >
          {copy === "public"
            ? "Continue to portion"
            : copy
              ? "Create copy"
              : edit
                ? "Save recipe"
                : "Create recipe"}
        </Button>
      </form>
    </Dialog>
  )
}
