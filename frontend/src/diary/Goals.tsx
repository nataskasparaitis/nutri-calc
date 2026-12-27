import { useMutation } from "@tanstack/react-query"
import { Eraser, Target } from "lucide-react"
import { useState, type SubmitEvent } from "react"
import { api, cache, useRead, type ApiError } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { decimal } from "../foods/food"
import { Button, Dialog, Field, Loading } from "../ui/controls"
import { keys, names, type Nutrient } from "./model"

type Targets = Partial<Record<Nutrient, number>>
type Response = { nutrition_goals: Targets }

function GoalForm({
  targets,
  save,
  busy,
}: {
  targets: Targets
  save: (goals: Targets) => void
  busy: boolean
}) {
  const [errors, setErrors] = useState<Partial<Record<Nutrient, string>>>({})
  function submit(e: SubmitEvent<HTMLFormElement>) {
    e.preventDefault()
    const form = new FormData(e.currentTarget)
    const next: Targets = {}
    const invalid: typeof errors = {}
    for (const key of keys) {
      const value = String(form.get(key) ?? "").trim()
      if (!value) continue
      const number = decimal(value)
      if (number === null) invalid[key] = "Use 0 to 99999.99 with up to two decimals."
      else next[key] = number
    }
    setErrors(invalid)
    if (!Object.keys(invalid).length && !busy) save(next)
  }
  return (
    <form onSubmit={submit} className="stack">
      <small>
        All goals are optional. Leave a field blank to remove its goal. Zero counts as a target.
      </small>
      <div className="goal-fields">
        {keys.map((key) => (
          <Field
            key={key}
            name={key}
            label={names[key] + (key === "calories" ? " (kcal)" : " (g)")}
            inputMode="decimal"
            defaultValue={targets[key] ?? ""}
            disabled={busy}
            error={errors[key]}
          />
        ))}
      </div>
      <Button type="submit" disabled={busy}>
        {busy ? "Saving…" : "Save goals"}
      </Button>
      {!!Object.keys(targets).length && (
        <Button icon={Eraser} className="plain" disabled={busy} onClick={() => save({})}>
          Clear all goals
        </Button>
      )}
    </form>
  )
}

function GoalDialog({ close }: { close: () => void }) {
  const user = useAccount()
  const path = "users/" + user.id + "/nutrition_goals"
  const goals = useRead<Response>(user.id, path, true, 0)
  const change = useMutation<Response, ApiError, Targets>({
    mutationFn: (values) =>
      api(
        path,
        Object.keys(values).length ? { method: "PUT", body: values } : { method: "DELETE" },
      ),
    onSuccess: (response) => {
      cache.setQueryData([user.id, path], response)
      void cache.invalidateQueries({
        queryKey: [user.id],
        predicate: (q) => String(q.queryKey[1]).includes("/nutrition/"),
      })
      close()
    },
  })
  return (
    <Dialog
      title="Daily goals"
      close={() => {
        if (!change.isPending) close()
      }}
    >
      {goals.isPending && <Loading />}
      <Failure error={goals.error} retry={goals.refetch} />
      {goals.data && !goals.error && (
        <GoalForm
          targets={goals.data.nutrition_goals}
          busy={change.isPending}
          save={(values) => change.mutate(values)}
        />
      )}
      <Failure error={change.error} />
    </Dialog>
  )
}

export function Goals({ configured }: { configured: boolean }) {
  const [open, setOpen] = useState(false)
  return (
    <>
      <Button icon={Target} className="plain" onClick={() => setOpen(true)}>
        {configured ? "Edit goals" : "Set goals"}
      </Button>
      {open && <GoalDialog close={() => setOpen(false)} />}
    </>
  )
}
