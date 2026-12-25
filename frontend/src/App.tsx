import { lazy, Suspense } from "react"
import { FoodPicker } from "./foods/FoodPicker"
import { Diary } from "./diary/Diary"
import { useDay } from "./diary/date"
import {
  createBrowserRouter,
  Navigate,
  useLocation,
  RouterProvider,
  Link,
  Route,
  Routes,
  useNavigate,
} from "react-router-dom"
import { QueryClientProvider } from "@tanstack/react-query"
import { Empty, Loading, Problem, Button } from "./ui/controls"
import { Shell } from "./ui/Shell"
import { Account, useSession, useAccount } from "./auth/session"

import { cache, useWrite } from "./api/client"
import { Failure } from "./api/Failure"

const Progress = lazy(() => import("./progress/Progress").then((m) => ({ default: m.Progress })))
const Popular = lazy(() => import("./recipes/Popular").then((m) => ({ default: m.Popular })))
const PublicRecipe = lazy(() =>
  import("./recipes/PublicRecipe").then((m) => ({ default: m.PublicRecipe })),
)
const RecipeDetails = lazy(() =>
  import("./recipes/RecipeDetails").then((m) => ({ default: m.RecipeDetails })),
)
const Recipes = lazy(() =>
  import("./recipes/Recipes").then((module) => ({ default: module.Recipes })),
)
const Edit = lazy(() => import("./diary/Edit").then((module) => ({ default: module.Edit })))
const Access = lazy(() => import("./auth/Access").then((module) => ({ default: module.Access })))
function Profile({ exit }: { exit: () => void }) {
  const user = useAccount()
  const { mutate, isPending, error } = useWrite<void>("session", "DELETE", exit)
  return (
    <section className="card stack">
      <h1>Account</h1>
      <p>
        {user.nickname} · {user.email}
      </p>
      {error?.status === 401 ? (
        <Button onClick={exit}>Session expired. Return to sign in</Button>
      ) : (
        <>
          <Failure error={error} />
          <div>
            <Button disabled={isPending} onClick={() => mutate(undefined)}>
              Sign out
            </Button>
          </div>
        </>
      )}
    </section>
  )
}
function LegacyAdd() {
  const { pathname, search, hash } = useLocation()
  return <Navigate replace to={{ pathname: pathname.replace(/^\/add/i, "/foods"), search, hash }} />
}

function Site() {
  const { user, change, refresh } = useSession()
  const navigate = useNavigate()
  const day = useDay()
  const { pathname, search } = useLocation()
  if (user === "loading")
    return (
      <main className="container">
        <Loading>Opening your diary…</Loading>
      </main>
    )
  if (user === "failed")
    return (
      <main className="container">
        <Problem retry={refresh}>Unable to check your session.</Problem>
      </main>
    )
  if (
    !user &&
    !new URLSearchParams(search).has("signin") &&
    /^\/public\/recipes\/[^/]+\/?$/.test(pathname)
  )
    return (
      <Shell sections={[]}>
        <Suspense fallback={<Loading />}>
          <Routes>
            <Route path="/public/recipes/:id" element={<PublicRecipe />} />
          </Routes>
        </Suspense>
      </Shell>
    )
  if (!user)
    return (
      <Suspense
        fallback={
          <main className="container">
            <Loading />
          </main>
        }
      >
        <Access
          onLogin={(account) => {
            const params = new URLSearchParams(search)
            if (params.has("signin")) {
              params.delete("signin")
              void navigate({ pathname, search: params.toString() }, { replace: true })
            }
            change(account)
          }}
        />
      </Suspense>
    )
  return (
    <Account.Provider value={user} key={user.id}>
      <Shell day={"?date=" + day} sections={["/", "/foods", "/recipes", "/progress", "/account"]}>
        <Routes>
          <Route path="/" element={<Diary />} />
          <Route
            path="/entries/:id"
            element={
              <Suspense fallback={<Loading />}>
                <Edit />
              </Suspense>
            }
          />
          <Route path="/add/*" element={<LegacyAdd />} />
          <Route
            path="/progress"
            element={
              <Suspense fallback={<Loading />}>
                <Progress />
              </Suspense>
            }
          />
          <Route path="/foods/*" element={<FoodPicker />} />
          <Route
            path="/public/recipes/:id"
            element={
              <Suspense fallback={<Loading />}>
                <PublicRecipe />
              </Suspense>
            }
          />
          <Route
            path="/recipes/popular"
            element={
              <Suspense fallback={<Loading />}>
                <Popular />
              </Suspense>
            }
          />
          <Route
            path="/recipes/:id"
            element={
              <Suspense fallback={<Loading />}>
                <RecipeDetails />
              </Suspense>
            }
          />
          <Route
            path="/recipes"
            element={
              <Suspense fallback={<Loading />}>
                <Recipes />
              </Suspense>
            }
          />
          <Route
            path="/account"
            element={
              <Profile
                exit={() => {
                  change(null)
                  void navigate("/", { replace: true })
                }}
              />
            }
          />
          <Route
            path="*"
            element={
              <Empty title="Page not found">
                <Link to="/">Go to diary</Link>
              </Empty>
            }
          />
        </Routes>
      </Shell>
    </Account.Provider>
  )
}
const router = createBrowserRouter([{ path: "*", element: <Site /> }])
export function App() {
  return (
    <QueryClientProvider client={cache}>
      <RouterProvider router={router} />
    </QueryClientProvider>
  )
}
