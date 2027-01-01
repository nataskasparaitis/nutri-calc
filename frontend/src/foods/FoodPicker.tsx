import { lazy, Suspense, useContext, useState } from "react"
import { ArrowLeft, Plus, Ellipsis, Tags } from "lucide-react"
import {
  Link,
  useLocation,
  useNavigate,
  useParams,
  type SetURLSearchParams,
} from "react-router-dom"
import { Account } from "../auth/session"
import { useRead } from "../api/client"
import { Failure } from "../api/Failure"
import { Log } from "../diary/Log"
import { asMeal } from "../diary/portion"
import { mealName } from "../diary/model"
import { Button, Loading, Empty } from "../ui/controls"
import { pack } from "../prices/format"
import { displayName } from "./displayName"
import { DetailFavorite } from "./Favorites"
import { FoodPhoto } from "./FoodPhoto"
import { menuQuality, type Food } from "./food"
import { NutritionLabel } from "./Preview"
import { EstimateSource } from "./EstimateSource"
import { SearchList } from "./SearchList"
import { servingSizes, sizeLabel } from "./servings"
import { returnFromFood, useFoodOrigin } from "./origin"
import "./foods.css"

const PickIngredient = lazy(() =>
  import("../recipes/Ingredients").then((m) => ({ default: m.PickIngredient })),
)
const FoodEditor = lazy(() => import("./Manage").then((module) => ({ default: module.FoodEditor })))
const Manage = lazy(() => import("./Manage").then((module) => ({ default: module.Manage })))

type Go = (path: string) => void

function SelectedFood({ id, action, go }: { id: number; action?: string; go: Go }) {
  const user = useContext(Account)
  const origin = useFoodOrigin()
  const [logging, setLogging] = useState(false)
  const result = useRead<{ item: Food }>(user?.id ?? 0, "items/" + id)
  if (result.error?.status === 404)
    return <Empty title="Food unavailable">This food may have been retired.</Empty>
  if (result.error) return <Failure error={result.error} retry={result.refetch} />
  if (!result.data) return <Loading />
  const food = result.data.item
  if (action && !user?.admin) return <Empty title="Only admins can manage this food" />
  if (action === "edit") return <FoodEditor food={food} go={go} />
  const managing = action === "manage"
  const picking = origin?.kind === "recipe" && origin.picker
  const size = pack(food, "")
  const quality = food.restaurant && menuQuality(food)
  return (
    <div className={"card stack selected-food" + (logging ? " is-logging" : "")}>
      <div className="product-heading">
        <FoodPhoto source={food.image_url} size="hero" />
        <div className="selected-name">
          <h1>{displayName(food.name, food)}</h1>
          {size && <strong className="product-pack">{size}</strong>}
          {food.serving_name && (
            <small>
              {servingSizes(food)
                .map((s) => "1 " + s.name + " · " + sizeLabel(s))
                .join("  /  ")}
            </small>
          )}
        </div>
        {user && <DetailFavorite food={food} />}
      </div>
      {food.restaurant && (
        <div className="small">
          {food.menu_url ? (
            <a href={food.menu_url} target="_blank" rel="noopener noreferrer">
              {food.restaurant} menu ↗
            </a>
          ) : (
            food.restaurant
          )}
          {quality && <p className="missing">{quality}</p>}
          {food.menu_note && <p>{food.menu_note}</p>}
        </div>
      )}
      {food.nutrition_estimate && <EstimateSource source={food.nutrition_estimate} />}
      {logging && user ? (
        <Log food={food} />
      ) : (
        <>
          {!food.menu_choices && <NutritionLabel food={food} />}
          {managing && <Manage food={food} go={go} />}
          {user && (
            <div className="product-actions">
              {picking && !managing && (
                <Suspense fallback={<Loading />}>
                  <PickIngredient origin={origin} item={food} />
                </Suspense>
              )}
              <Button
                className={picking && !managing ? "soft" : ""}
                icon={Plus}
                onClick={() => setLogging(true)}
              >
                Log food
              </Button>
            </div>
          )}
        </>
      )}
    </div>
  )
}

function FoodScreen({ part, go }: { part: string; go: Go }) {
  const user = useContext(Account)
  if (part === "new")
    return user?.admin === true ? (
      <FoodEditor go={go} />
    ) : (
      <Empty title="Only admins can create foods" />
    )
  const match = /^([1-9]\d*)(?:\/(manage|edit))?$/.exec(part)
  if (!match || !Number.isSafeInteger(Number(match[1]))) return <Empty title="Food not found" />
  return <SelectedFood key={part} id={Number(match[1])} action={match[2]} go={go} />
}

export function FoodPicker({ setGalleryParams }: { setGalleryParams: SetURLSearchParams }) {
  const user = useContext(Account)
  const navigate = useNavigate()
  const { search, state } = useLocation()
  const origin = useFoodOrigin()
  const params = new URLSearchParams(search)
  params.set("signin", "1")
  const meal = asMeal(params.get("meal"))
  const part = (useParams()["*"] ?? "").replace(/\/$/, "")
  function go(value: string) {
    void navigate("/foods" + value + search, { state: value && origin ? state : null })
  }
  const details = useRead<{ item: Food }>(
    user?.id ?? 0,
    "items/" + part,
    !!user && /^\d+$/.test(part),
  )
  const previous = returnFromFood(origin, user?.id)
  function back() {
    if (previous) void navigate(previous.path, { state: previous.state })
    else go("")
  }
  return (
    <div className={part ? "narrow stack food-screen" : "stack catalog"}>
      {part ? (
        <div className="row wrap spread portion-actions">
          <Button className="plain" onClick={back}>
            <ArrowLeft size={18} />
            {previous?.label ?? "Back to foods"}
          </Button>
          {user && /^\d+$/.test(part) && (
            <div className="row">
              {details.data && !details.data.item.restaurant && (
                <Link
                  className="btn plain"
                  to={"/prices/" + part + search}
                  state={origin ? state : null}
                >
                  <Tags aria-hidden="true" size={18} />
                  Prices
                </Link>
              )}
              {user?.admin && (
                <Button
                  className="plain"
                  title="Manage food"
                  aria-label="Manage"
                  onClick={() => go("/" + part + "/manage")}
                >
                  <Ellipsis size={22} />
                </Button>
              )}
            </div>
          )}
          {!user && (
            <Link className="btn soft" to={{ search: params.toString() }}>
              Sign in
            </Link>
          )}
        </div>
      ) : (
        <div className="row wrap spread catalog-actions">
          <h1>{user && meal ? "Add to " + mealName(meal) : "Foods"}</h1>
          {!user && (
            <Link className="btn soft" to={{ search: params.toString() }}>
              Sign in
            </Link>
          )}
          {user?.admin && (
            <Button icon={Plus} className="soft create-food" onClick={() => go("/new")}>
              Create food
            </Button>
          )}
        </div>
      )}
      <SearchList
        active={!part}
        setGalleryParams={setGalleryParams}
        choose={(id) => go("/" + id)}
      />
      {part && (
        <Suspense fallback={<Loading />}>
          <FoodScreen part={part} go={go} />
        </Suspense>
      )}
    </div>
  )
}
