import { useState } from "react"
import { cache, useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { Button, Dialog, Field } from "../ui/controls"
import { useAccount } from "../auth/session"
import { recipesPath, type Recipe } from "./model"

type Props = { recipe?: Recipe; copy?: boolean; close: () => void; saved: (id: number) => void }
export function RecipeForm({ recipe, copy, close, saved }: Props) {
  const user = useAccount()
  const start = recipe?.name ?? ""
  const [name, set] = useState(copy ? "" : start)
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
          if (!request.isPending && name.trim()) request.mutate({ name: name.trim() })
        }}
      >
        {copy && (
          <p>Give your private copy of {start} a new name. Ingredients will be copied too.</p>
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
        <Failure error={request.error} />
        <Button type="submit" disabled={!name.trim() || name.trim() === start || request.isPending}>
          {copy ? "Create copy" : edit ? "Save recipe" : "Create recipe"}
        </Button>
      </form>
    </Dialog>
  )
}
