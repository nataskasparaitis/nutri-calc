import { useId } from "react"
import { sizeLabel, type ServingSize } from "../foods/servings"

type Props = {
  label: string
  sizes: ServingSize[]
  selected?: ServingSize
  disabled?: boolean
  choose: (size?: ServingSize) => void
}

export function IngredientMeasure({ label, sizes, selected, disabled, choose }: Props) {
  const group = useId()
  const volume = sizes[0]?.millilitres != null
  const base = volume ? "Millilitres" : "Grams"
  // Keep short choices visible. User-defined names can be up to 60 characters.
  if (sizes.length > 2 || sizes.some((size) => size.name.length > 7)) {
    return (
      <select
        aria-label={label}
        disabled={disabled}
        value={selected?.name ?? ""}
        onChange={(event) => choose(sizes.find((size) => size.name === event.target.value))}
      >
        <option value="">{base}</option>
        {sizes.map((size) => (
          <option value={size.name} key={size.name}>
            {size.name} · {sizeLabel(size)}
          </option>
        ))}
      </select>
    )
  }
  return (
    <div className="ingredient-measures" role="radiogroup" aria-label={label}>
      {[undefined, ...sizes].map((size) => (
        <label key={size?.name ?? ""}>
          <input
            type="radio"
            name={group}
            checked={selected === size}
            disabled={disabled}
            onChange={() => choose(size)}
          />
          <span>{size?.name ?? (volume ? "ml" : base)}</span>
        </label>
      ))}
    </div>
  )
}
