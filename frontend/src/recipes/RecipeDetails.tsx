import { Ingredients } from "./Ingredients"
import { Batch } from "./Batch"
import { useState } from "react"
import { Link, useLocation, useNavigate, useParams } from "react-router-dom"
import { cache, useRead, useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { Button, Confirm, Loading, Empty } from "../ui/controls"
import { useAccount } from "../auth/session"
import { RecipePhoto } from "./RecipePhoto"
import { RecipeForm } from "./RecipeForm"
import { RecipeFavorite } from "./RecipeFavorite"
import { recipesPath, type Recipe } from "./model"

export function RecipeDetails({ shared = false }: { shared?: boolean }) {
  const { id } = useParams()
  const { search } = useLocation()
  const user = useAccount()
  const valid = /^[1-9]\d*$/.test(id ?? "") && Number.isSafeInteger(Number(id))
  const path = (shared ? "public_recipes" : recipesPath(user.id)) + "/" + id
  const result = useRead<{ recipe: Recipe }>(user.id, path, valid, 0)
  return (
    <div className="stack narrow">
      <Link to={"/recipes" + search}>Back to recipes</Link>
      {!valid || result.error?.status === 404 ? (
        <Empty title="Recipe unavailable" />
      ) : result.error ? (
        <Failure error={result.error} retry={result.refetch} />
      ) : !result.data ? (
        <Loading />
      ) : shared ? (
        <div className="card stack">
          <RecipePhoto recipe={result.data.recipe} small />
          <h1>{result.data.recipe.name}</h1>
          {result.data.recipe.description && (
            <p className="recipe-description">{result.data.recipe.description}</p>
          )}
          <RecipeFavorite id={result.data.recipe.id} />
        </div>
      ) : (
        <Owner key={id} recipe={result.data.recipe} path={path} />
      )}
    </div>
  )
}

function Owner({ recipe, path }: { recipe: Recipe; path: string }) {
  const user = useAccount()
  const navigate = useNavigate()
  const { search } = useLocation()
  const logging = new URLSearchParams(search).get("log") === "1"
  const [action, show] = useState<"edit" | "copy" | "retire">()
  const retire = useWrite(path, "DELETE", () => {
    void cache.invalidateQueries({ queryKey: [user.id], refetchType: "none" })
    void navigate("/recipes" + search, { replace: true })
  })
  if (user.id !== recipe.user_id) return <Empty title="Recipe unavailable" />
  if (logging)
    return (
      <>
        <h1>{recipe.name}</h1>
        <Batch recipe={recipe} path={path} />
        <Link
          to={
            "/recipes/" +
            recipe.id +
            "?" +
            new URLSearchParams([...new URLSearchParams(search)].filter(([k]) => k !== "log"))
          }
        >
          Manage recipe
        </Link>
      </>
    )
  return (
    <>
      <div className="card stack">
        <div className="row wrap spread">
          <div className="row">
            <RecipePhoto recipe={recipe} small />
            <h1>{recipe.name}</h1>
          </div>
          <RecipeFavorite id={recipe.id} />
        </div>
        {recipe.description && <p className="recipe-description">{recipe.description}</p>}
        <div className="row wrap">
          <Button className="soft" onClick={() => show("edit")}>
            Edit recipe
          </Button>
          <Button className="plain" onClick={() => show("copy")}>
            Duplicate
          </Button>
          <Button className="plain" onClick={() => show("retire")}>
            Retire
          </Button>
        </div>
      </div>
      <Ingredients path={path} />
      <Batch recipe={recipe} path={path} />
      {action === "retire" ? (
        <Confirm
          title="Retire recipe?"
          action="Retire recipe"
          busy={retire.isPending}
          confirm={() => retire.mutate(undefined)}
          cancel={() => show(undefined)}
        >
          <p>
            Remove {recipe.name} from active recipes and favorites? Previously logged portions stay
            in your diary.
          </p>
          <Failure error={retire.error} />
        </Confirm>
      ) : (
        action && (
          <RecipeForm
            recipe={recipe}
            copy={action === "copy"}
            close={() => show(undefined)}
            saved={(id) => {
              show(undefined)
              if (id !== recipe.id) void navigate("/recipes/" + id + search)
            }}
          />
        )
      )}
    </>
  )
}
