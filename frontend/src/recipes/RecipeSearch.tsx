import { useId, useRef, type ReactNode } from "react"
import { Search, X } from "lucide-react"
import { Button } from "../ui/controls"
import type { RecipeQuery } from "./useRecipeSearch"

export function RecipeSearch({ query, children }: { query: RecipeQuery; children?: ReactNode }) {
  const id = useId()
  const input = useRef<HTMLInputElement>(null)
  return (
    <div className="row wrap filter-form">
      <div className="field">
        <label htmlFor={id}>Name or description</label>
        <div className="search">
          <Search size={20} aria-hidden="true" />
          <input
            id={id}
            type="text"
            role="searchbox"
            ref={input}
            enterKeyHint="search"
            value={query.text}
            maxLength={191}
            onChange={(e) => query.change(e.target.value)}
            onKeyDown={(e) => {
              if (e.nativeEvent.isComposing) return
              if (e.key === "Enter") query.submit()
              if (e.key === "Escape") query.change("")
            }}
          />
          {query.text && (
            <Button
              className="plain"
              aria-label="Clear search"
              onClick={() => {
                query.change("")
                input.current?.focus()
              }}
            >
              <X size={20} aria-hidden="true" />
            </Button>
          )}
        </div>
      </div>
      {children}
    </div>
  )
}
