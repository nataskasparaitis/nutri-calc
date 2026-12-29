import { Pencil, Copy, Archive, ArrowLeft, Settings2 } from "lucide-react"
import { useFoodOrigin } from "../foods/origin"
import { SharedLink } from "./Sharing"
import { Ingredients } from "./Ingredients"
import { Batch, LogPortionLink } from "./Batch"
import { useState } from "react"
import { Link, useLocation, useNavigate, useParams } from "react-router-dom"
import { cache, useRead, useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { Button, Confirm, Loading, Empty } from "../ui/controls"
import { useAccount } from "../auth/session"
import { RecipePhoto } from "./RecipePhoto"
import { RecipeForm } from "./RecipeForm"
import { RecipeHeading } from "./RecipeHeading"
import { recipesPath, type Recipe } from "./model"

export function RecipeDetails() {
  const { id } = useParams()
  const origin = useFoodOrigin()
  const diary = origin?.kind === "diary"
  const { search } = useLocation()
  const user = useAccount()
  const valid = /^[1-9]\d*$/.test(id ?? "") && Number.isSafeInteger(Number(id))
  const path = recipesPath(user.id) + "/" + id
  const result = useRead<{ recipe: Recipe }>(user.id, path, valid, 0)
  return (
    <div className="stack narrow recipe-screen">
      <Link className="icon-link" to={diary ? "/" + origin.search : "/recipes" + search}>
        <ArrowLeft aria-hidden="true" size={18} />
        {diary ? "Back to diary" : "Back to recipes"}
      </Link>
      {!valid || result.error?.status === 404 ? (
        <Empty title="Recipe unavailable" />
      ) : result.error ? (
        <Failure error={result.error} retry={result.refetch} />
      ) : !result.data ? (
        <Loading />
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
        <div className="row recipe-log-heading">
          <RecipePhoto recipe={recipe} size="medium" />
          <h1>{recipe.name}</h1>
        </div>
        <Batch recipe={recipe} path={path} />
        <Link
          className="icon-link"
          to={
            "/recipes/" +
            recipe.id +
            "?" +
            new URLSearchParams([...new URLSearchParams(search)].filter(([k]) => k !== "log"))
          }
        >
          <Settings2 aria-hidden="true" size={18} />
          Manage recipe
        </Link>
      </>
    )
  return (
    <>
      <div className="card stack">
        <RecipeHeading recipe={recipe}>
          <LogPortionLink path={path} />
        </RecipeHeading>
        {recipe.description && <p className="recipe-description">{recipe.description}</p>}
        <div className="stack recipe-tools">
          <SharedLink recipe={recipe} />
          <div className="row wrap">
            <Button icon={Pencil} className="soft" onClick={() => show("edit")}>
              Edit recipe
            </Button>
            <Button icon={Copy} className="plain" onClick={() => show("copy")}>
              Duplicate
            </Button>
            <Button icon={Archive} className="plain" onClick={() => show("retire")}>
              Retire
            </Button>
          </div>
        </div>
      </div>
      <Ingredients recipeId={recipe.id} />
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
