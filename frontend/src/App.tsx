import { createBrowserRouter, RouterProvider, Link, Route, Routes } from "react-router-dom"
import { Empty } from "./ui/controls"
import { Shell } from "./ui/Shell"
export function Missing() {
  return (
    <Empty title="Page not found">
      <Link to="/">Go to diary</Link>
    </Empty>
  )
}
export function Site() {
  return (
    <Shell sections={["/", "/foods", "/recipes", "/progress", "/account"]}>
      <Routes>
        {["Diary", "Foods", "Recipes", "Progress", "Account", "Add food"].map((name, i) => (
          <Route
            key={name}
            path={["/", "/foods", "/recipes", "/progress", "/account", "/add"][i]}
            element={<h1>{name}</h1>}
          />
        ))}
        <Route path="*" element={<Missing />} />
      </Routes>
    </Shell>
  )
}
const router = createBrowserRouter([{ path: "*", element: <Site /> }])
export function App() {
  return <RouterProvider router={router} />
}
