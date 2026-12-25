import { Goals } from "./Goals"
import { ChevronDown } from "lucide-react"
import { useState } from "react"
import { Button } from "../ui/controls"
import { keys, names, amount, type Daily, type Nutrient } from "./model"
function remaining(data: Daily, k: Nutrient) {
  const { remaining, goal } = data.nutrition[k]
  if (goal == null) return "—"
  return data.missing_counts[k] > 0 || remaining == null
    ? "Unknown"
    : amount(remaining, k === "calories" ? "kcal" : "g")
}
const setting = "diary.expandNutrients"
function expandedByDefault() {
  try {
    return localStorage.getItem(setting) === "yes"
  } catch {
    return false
  }
}

function Energy({ data }: { data: Daily }) {
  const { consumed, goal, remaining } = data.nutrition.calories
  const partial = data.missing_counts.calories > 0
  const showBalance = !partial && goal != null && remaining != null
  return (
    <div className="energy">
      {showBalance && (
        <strong>
          {amount(Math.abs(remaining), "kcal")} <span>{remaining < 0 ? "Over goal" : "left"}</span>
        </strong>
      )}
      <div className={showBalance ? "small" : "energy-total"}>
        {consumed} kcal {partial ? "known*" : "eaten"}
        {goal != null && (
          <>
            {" "}
            of <span>{amount(goal, "kcal")}</span>
          </>
        )}
      </div>
      {showBalance && goal > 0 && (
        <progress
          aria-label="Energy goal"
          value={Math.min(goal, Math.max(0, consumed))}
          max={goal}
        />
      )}
    </div>
  )
}

export function NutritionSummary({ data }: { data: Daily }) {
  const [expanded, setExpanded] = useState(expandedByDefault)
  const { protein } = data.nutrition
  const configured = keys.some((k) => data.nutrition[k].goal != null)
  function toggle() {
    setExpanded(!expanded)
    try {
      localStorage.setItem(setting, expanded ? "no" : "yes")
    } catch {
      /* Storage is optional. */
    }
  }
  return (
    <section className="card stack summary">
      <div className="row spread wrap">
        <h2>Daily nutrition</h2>
        <Goals configured={configured} />
      </div>
      <Energy data={data} />
      <div className="compact-nutrients">
        {!expanded && (
          <div className="row spread wrap">
            <strong>Protein</strong>
            <span>
              {amount(protein.consumed)}
              {data.missing_counts.protein > 0 ? " known*" : ""}
              {protein.goal != null && (
                <>
                  {" "}
                  of <span>{amount(protein.goal)}</span>
                </>
              )}
            </span>
          </div>
        )}
        <Button
          className="plain"
          aria-expanded={expanded}
          aria-controls="daily-nutrients"
          onClick={toggle}
        >
          All nutrients <ChevronDown size={18} />
        </Button>
      </div>
      <table id="daily-nutrients" className={expanded ? "" : "compact-hidden"}>
        <thead>
          <tr>
            {(configured ? ["Nutrient", "Eaten", "Goal", "Left"] : ["Nutrient", "Eaten"]).map(
              (s) => (
                <th key={s}>{s}</th>
              ),
            )}
          </tr>
        </thead>
        <tbody>
          {keys.slice(1).map((k) => (
            <tr key={k} className={k}>
              <th scope="row">
                <i />
                {names[k]}
              </th>
              <td>
                {amount(data.nutrition[k].consumed)}
                {data.missing_counts[k] > 0 ? "*" : ""}
              </td>
              {configured && (
                <>
                  <td>{data.nutrition[k].goal == null ? "—" : amount(data.nutrition[k].goal)}</td>
                  <td>{remaining(data, k)}</td>
                </>
              )}
            </tr>
          ))}
        </tbody>
      </table>
      {data.unknown_entries > 0 && (
        <small>
          * Partial totals include known amounts only. Missing{" "}
          {keys
            .filter((k) => data.missing_counts[k] > 0)
            .map((k) => names[k])
            .join(", ")}
          .
        </small>
      )}
    </section>
  )
}
