import { AssetNotice } from "./AssetNotice"
import { Market, defaults } from "./prices/market"
import { useState } from "react"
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
  useSearchParams,
} from "react-router-dom"
import { QueryClientProvider } from "@tanstack/react-query"
import { Loading, Problem } from "./ui/controls"
import { Shell } from "./ui/Shell"
import { Account, useAccount, useSession } from "./auth/session"

import { cache } from "./api/client"

const Dashboard = lazy(() => import("./retail/Dashboard").then((m) => ({ default: m.Dashboard })))
const Refresh = lazy(() => import("./retail/Refresh").then((m) => ({ default: m.Refresh })))
const Imports = lazy(() => import("./retail/Imports").then((m) => ({ default: m.Imports })))
const ProductPrices = lazy(() =>
  import("./prices/ProductPrices").then((m) => ({ default: m.ProductPrices })),
)
const Prices = lazy(() => import("./prices/Preferences").then((m) => ({ default: m.Prices })))
function Shopping({ children }: { children: React.ReactNode }) {
  const initial = useAccount().store_preferences
  const [choice, change] = useState(() => ({ ...defaults, ...initial }))
  const [saved, remember] = useState(initial)
  return <Market.Provider value={{ choice, change, saved, remember }}>{children}</Market.Provider>
}
const Groceries = lazy(() =>
  import("./groceries/Groceries").then((m) => ({ default: m.Groceries })),
)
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
const Profile = lazy(() => import("./auth/Profile").then((m) => ({ default: m.Profile })))
function LegacyAdd() {
  const { pathname, search, hash } = useLocation()
  return <Navigate replace to={{ pathname: pathname.replace(/^\/add/i, "/foods"), search, hash }} />
}

function MissingPage() {
  const day = useDay()
  return (
    <section className="card narrow empty">
      <h1>Page not found</h1>
      <p>Check the link or return to your food diary.</p>
      <Link className="btn" to={"/?date=" + day}>
        Go to diary
      </Link>
    </section>
  )
}

function Site() {
  const { user, change, refresh } = useSession()
  const navigate = useNavigate()
  // Descendant <Routes> only forward part of the navigation options. Use the
  // data router here so list changes can commit synchronously before typing.
  const [, setGalleryParams] = useSearchParams()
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
  const guestPage =
    /^\/public\/recipes\/[^/]+\/?$/.test(pathname) || /^\/foods(?:\/[1-9]\d*)?\/?$/.test(pathname)
  if (!user && guestPage && !new URLSearchParams(search).has("signin"))
    return (
      <Shell sections={[]}>
        <Suspense fallback={<Loading />}>
          <Routes>
            <Route path="/public/recipes/:id" element={<PublicRecipe />} />
            <Route path="/foods/*" element={<FoodPicker setGalleryParams={setGalleryParams} />} />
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
          refresh={refresh}
          onLogin={(account) => {
            const params = new URLSearchParams(search)
            if (params.has("signin")) {
              params.delete("signin")
              void navigate(
                { pathname, search: params.toString() },
                { replace: true, flushSync: true },
              )
            }
            change(account)
          }}
        />
      </Suspense>
    )
  return (
    <Account.Provider value={user} key={user.id}>
      <Shopping>
        <Shell
          day={"?date=" + day}
          sections={["/", "/foods", "/recipes", "/groceries", "/progress", "/account"]}
        >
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
            <Route
              path="/groceries/:id?"
              element={
                <Suspense fallback={<Loading />}>
                  <Groceries />
                </Suspense>
              }
            />
            <Route
              path="/catalog"
              element={
                user.admin ? (
                  <Suspense fallback={<Loading />}>
                    <Dashboard />
                  </Suspense>
                ) : (
                  <MissingPage />
                )
              }
            />
            <Route
              path="/price-checks"
              element={
                user.admin ? (
                  <Suspense fallback={<Loading />}>
                    <Refresh />
                  </Suspense>
                ) : (
                  <MissingPage />
                )
              }
            />
            <Route
              path="/imports/:id?"
              element={
                user.admin ? (
                  <Suspense fallback={<Loading />}>
                    <Imports />
                  </Suspense>
                ) : (
                  <MissingPage />
                )
              }
            />
            <Route
              path="/prices/:id"
              element={
                <Suspense fallback={<Loading />}>
                  <ProductPrices />
                </Suspense>
              }
            />
            <Route
              path="/prices"
              element={
                <Suspense fallback={<Loading />}>
                  <Prices />
                </Suspense>
              }
            />
            <Route path="/foods/*" element={<FoodPicker setGalleryParams={setGalleryParams} />} />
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
                  <Popular setGalleryParams={setGalleryParams} />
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
                  <Recipes setGalleryParams={setGalleryParams} />
                </Suspense>
              }
            />
            <Route
              path="/account"
              element={
                <Suspense fallback={<Loading />}>
                  <Profile
                    refresh={refresh}
                    update={change}
                    exit={() => {
                      change(null)
                      void navigate("/", { replace: true })
                    }}
                  />
                </Suspense>
              }
            />
            <Route path="*" element={<MissingPage />} />
          </Routes>
        </Shell>
      </Shopping>
    </Account.Provider>
  )
}
const router = createBrowserRouter([
  {
    path: "*",
    element: <Site />,
    errorElement: (
      <main className="container">
        <h1>This page couldn’t load</h1>
        <p>Check your connection or reload the page to try again.</p>
        <a href="/">Return to diary</a>
      </main>
    ),
  },
])
export function App() {
  return (
    <QueryClientProvider client={cache}>
      <AssetNotice />
      <RouterProvider router={router} />
    </QueryClientProvider>
  )
}
