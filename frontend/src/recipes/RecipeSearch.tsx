import { useState, type ReactNode } from "react"
import { useSearchParams } from "react-router-dom"
import { Search, X } from "lucide-react"
import { Button, Field } from "../ui/controls"
import { withPage } from "../ui/pageParams"

type Props = {
  term: string
  setTerm: (term: string) => void
  submit: () => void
  children?: ReactNode
}

export function RecipeSearch({ term, setTerm, submit, children }: Props) {
  return (
    <form
      className="row wrap filter-form"
      onSubmit={(e) => {
        e.preventDefault()
        submit()
      }}
    >
      <Field
        label="Name or description"
        type="search"
        value={term}
        maxLength={191}
        onChange={(e) => setTerm(e.target.value)}
      />
      <Button icon={Search} type="submit">
        Search
      </Button>
      {children}
    </form>
  )
}

export function CollectionSearch({ search }: { search: string }) {
  const [params, update] = useSearchParams()
  const [term, setTerm] = useState(search)

  function apply(text: string) {
    const next = withPage(params, 1)
    if (text) next.set("search", text)
    else next.delete("search")
    void update(next)
  }

  return (
    <RecipeSearch term={term} setTerm={setTerm} submit={() => apply(term.trim())}>
      {search && (
        <Button type="button" className="plain" icon={X} onClick={() => apply("")}>
          Clear search
        </Button>
      )}
    </RecipeSearch>
  )
}
