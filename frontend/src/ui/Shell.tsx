import {
  ShoppingBasket,
  BookOpen,
  Carrot,
  ChartNoAxesCombined,
  ChefHat,
  CircleUserRound,
  Plus,
} from "lucide-react"
import { Link, NavLink, useLocation } from "react-router-dom"
import { useLayoutEffect, type ReactNode } from "react"
export function Brand() {
  return (
    <span className="brand">
      <svg width="37" height="37" viewBox="0 0 40 40" aria-hidden="true">
        <path fill="#14744e" d="M3 16h34a17 17 0 0 1-34 0" />
        <path fill="#80b746" d="M19 14Q6 16 6 3q13-1 13 11" />
        <path fill="#14744e" d="M21 14Q21 0 37 2q-1 14-16 12" />
        <path d="M9 21q2 6 8 7" fill="none" stroke="#fff" strokeWidth="2.6" strokeLinecap="round" />
      </svg>
      NutriCalc
    </span>
  )
}
const links = [
  ["/", "Diary", BookOpen],
  ["/foods", "Foods", Carrot],
  ["/recipes", "Recipes", ChefHat],
  ["/groceries", "Lists", ShoppingBasket],
  ["/progress", "Progress", ChartNoAxesCombined],
  ["/account", "Account", CircleUserRound],
] as const

export function Shell({
  children,
  sections,
  day = "",
}: {
  children: ReactNode
  sections: readonly string[]
  day?: string
}) {
  const { pathname } = useLocation()
  // Set route focus before paint so we never take focus back from a keyboard action.
  useLayoutEffect(() => {
    if (document.activeElement?.classList.contains("food-row")) return
    document.getElementById("content")?.focus({ preventScroll: true })
    window.scrollTo(0, 0)
  }, [pathname])
  return (
    <>
      <a href="#content" className="skip">
        Skip to content
      </a>
      <header>
        <div className="container row spread">
          <Link className="home" to={"/" + day}>
            <Brand />
          </Link>
          {sections.length > 0 && (
            <nav aria-label="Main">
              {links
                .filter(([path]) => sections.includes(path))
                .map(([path, label, Icon]) => (
                  <NavLink
                    aria-label={path === "/groceries" ? "Grocery lists" : undefined}
                    key={path}
                    to={path + day}
                    end={path === "/"}
                  >
                    <Icon size={20} />
                    {label}
                  </NavLink>
                ))}
            </nav>
          )}
          {pathname === "/" && (
            <Link to={"/foods" + day} className="btn">
              <Plus size={19} />
              Log food
            </Link>
          )}
        </div>
      </header>
      <main id="content" className="container" tabIndex={-1}>
        {children}
      </main>
    </>
  )
}
