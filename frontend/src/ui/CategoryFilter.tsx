import type { LucideIcon } from "lucide-react"
import { LayoutGrid, Check } from "lucide-react"
import "./category.css"

export type Categories = Record<string, readonly [string, LucideIcon]>

export function categoryFrom(params: URLSearchParams, categories: Categories) {
  const value = params.get("category")
  return value && Object.hasOwn(categories, value) ? value : undefined
}

export function CategoryFilter({
  categories,
  available,
  value = "",
  choose,
}: {
  categories: Categories
  available?: string[]
  value?: string
  choose: (value: string) => void
}) {
  const visible = available
    ? Object.fromEntries(Object.entries(categories).filter(([id]) => available.includes(id)))
    : categories
  const choices: Categories = { "": ["Everything", LayoutGrid], ...visible }
  return (
    <aside aria-label="Categories" className="category-filter">
      <label className="category-select">
        Category
        <select value={value} onChange={(event) => choose(event.target.value)}>
          {Object.entries(choices).map(([key, [label]]) => (
            <option key={key} value={key}>
              {label}
            </option>
          ))}
        </select>
      </label>
      <div className="category-list" role="group" aria-label="Category">
        <h2>Categories</h2>
        {Object.entries(choices).map(([key, [label, Icon]]) => (
          <button key={key} type="button" aria-pressed={key === value} onClick={() => choose(key)}>
            <Icon aria-hidden="true" size={18} />
            {label}
            {key === value && <Check size={16} aria-hidden="true" />}
          </button>
        ))}
      </div>
    </aside>
  )
}
