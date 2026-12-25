import { Goals } from "./Goals"
import { Flame } from "lucide-react"
import { keys, names, amount, type Daily, type Nutrient } from "./model"
function remaining(data: Daily, k: Nutrient) {
  const { remaining, goal } = data.nutrition[k]
  if (goal == null) return "No goal"
  return remaining == null ? "Unknown" : amount(remaining, k === "calories" ? "kcal" : "g")
}
export function NutritionSummary({ data }: { data: Daily }) {
  const { calories } = data.nutrition
  const progress = calories.goal ? Math.min(100, (calories.consumed / calories.goal) * 100) : 0
  return (
    <section className="card stack summary">
      <div className="row spread wrap">
        <h2>Daily nutrition</h2>
        <Goals />
      </div>
      <div className="energy">
        <div className="ring">
          <svg viewBox="0 0 120 120" aria-hidden="true">
            <circle cx="60" cy="60" r="54" pathLength="100" stroke="#d8edde" />
            <circle
              cx="60"
              cy="60"
              r="54"
              pathLength="100"
              stroke="var(--green)"
              strokeDasharray={progress + " 100"}
            />
          </svg>
          <Flame color="#ce641a" fill="#ffdf92" size={23} />
          <strong>{calories.consumed}</strong>
          <small>kcal eaten{data.missing_counts.calories > 0 ? "*" : ""}</small>
        </div>
        <div>
          <small>Daily goal</small>
          <strong>{calories.goal == null ? "No goal" : amount(calories.goal, "kcal")}</strong>
          <small>
            {calories.remaining != null && calories.remaining < 0 ? "Over goal" : "Remaining"}
          </small>
          <strong>
            {calories.remaining != null && calories.remaining < 0
              ? amount(-calories.remaining, "kcal")
              : remaining(data, "calories")}
          </strong>
        </div>
      </div>
      <table>
        <thead>
          <tr>
            {["Nutrient", "Eaten", "Goal", "Left"].map((s) => (
              <th key={s}>{s}</th>
            ))}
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
              <td>{data.nutrition[k].goal == null ? "—" : amount(data.nutrition[k].goal)}</td>
              <td>{remaining(data, k)}</td>
            </tr>
          ))}
        </tbody>
      </table>
      {data.unknown_entries > 0 && (
        <small>* Partial total. One or more entries have missing nutrition.</small>
      )}
    </section>
  )
}
