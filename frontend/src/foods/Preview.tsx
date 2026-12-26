import { useEffect, useState } from "react"
import { keys, names, amount, type Nutrition } from "../diary/model"
import { useRead } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Loading } from "../ui/controls"
import { perHundred, labelUnit, type Food } from "./food"

export function useDebounce<T>(input: T) {
  const [settled, set] = useState(input)
  useEffect(() => {
    const timer = window.setTimeout(() => set(input), 250)
    return () => clearTimeout(timer)
  }, [input])
  return settled
}
export function LabelValues({ values }: { values: Nutrition | null }) {
  return (
    <dl className="values">
      {keys.map((k) => (
        <div key={k} className={k}>
          <dt>{names[k]}</dt>
          <dd className={values?.[k] == null ? "muted" : undefined}>
            {amount(values?.[k], k === "calories" ? "kcal" : "g")}
          </dd>
        </div>
      ))}
    </dl>
  )
}
export function Preview({ food, quantity }: { food: Food; quantity: number | null }) {
  const user = useAccount()
  const measure = labelUnit(food) === "ml" ? "millilitres" : "grams"
  const settled = useDebounce(quantity)
  const valid = quantity != null && quantity === settled
  const result = useRead<{ nutrition: Nutrition }>(
    user.id,
    "items/" + food.id + "/nutrition?" + measure + "=" + quantity,
    valid && quantity !== 100,
  )
  if (!quantity)
    return <p className="muted">Enter a positive amount with up to two decimal places.</p>
  if (quantity === 100) return <LabelValues values={perHundred(food)} />
  if (!valid || result.isPending) return <Loading>Calculating portion…</Loading>
  if (result.error) return <Failure error={result.error} retry={result.refetch} />
  return <LabelValues values={result.data.nutrition} />
}
