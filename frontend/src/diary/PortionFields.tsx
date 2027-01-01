import { CalendarDays } from "lucide-react"
import { useState, type ReactNode } from "react"
import { Button, Field } from "../ui/controls"
import { meals, mealName } from "./model"
import type { Draft } from "./portion"
import { AmountFields, type AmountOptions } from "./AmountFields"

export function PortionFields({
  draft,
  update,
  children,
  hideAmount,
  ...options
}: AmountOptions & {
  draft: Draft
  update: (value: Draft) => void
  children?: ReactNode
  hideAmount?: boolean
}) {
  const { editing } = options
  const [showDate, setShowDate] = useState(false)
  const dateField = (
    <Field
      label="Date"
      type="date"
      min="1000-01-01"
      max="9999-12-31"
      required
      value={draft.date}
      onChange={(e) => update({ ...draft, date: e.target.value })}
    />
  )
  return (
    <>
      <div className="pair">
        {!editing && dateField}
        <div className="field">
          <label htmlFor="meal">Meal</label>
          <select
            id="meal"
            value={draft.meal}
            onChange={(e) => update({ ...draft, meal: e.target.value })}
          >
            {[null, ...meals].map((meal) => (
              <option key={meal ?? ""} value={meal ?? ""}>
                {mealName(meal)}
              </option>
            ))}
          </select>
        </div>
        {editing &&
          (showDate ? (
            dateField
          ) : (
            <Button
              className="plain change-day"
              icon={CalendarDays}
              onClick={() => setShowDate(true)}
            >
              Change day
            </Button>
          ))}
      </div>
      {!hideAmount && (
        <AmountFields
          {...options}
          draft={draft}
          update={(amount) => update({ ...draft, ...amount })}
        />
      )}
      {children}
    </>
  )
}
