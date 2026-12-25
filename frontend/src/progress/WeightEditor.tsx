import { useState } from "react"
import { Dialog, Field, Button } from "../ui/controls"
import { useAccount } from "../auth/session"
import { useRead, useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { positive } from "../foods/food"
import { isDay, localDay } from "../diary/date"

export type Measurement = { id: number; measured_on: string; kilograms: number }
type Props = {
  edit: (entry: Measurement) => void
  path: string
  entry: Measurement | null
  close: () => void
  done: () => void
  refresh: () => void
}

export function WeightEditor({ path, entry, close, done, refresh, edit }: Props) {
  const [date, setDate] = useState(entry?.measured_on ?? localDay())
  const [value, setValue] = useState(entry ? String(entry.kilograms) : "")
  const [confirm, ask] = useState(false)
  const url = entry ? path + "/" + entry.id : path
  const save = useWrite(url, entry ? "PATCH" : "POST", done)
  const remove = useWrite(url, "DELETE", done)
  const busy = save.isPending || remove.isPending
  const error = confirm ? remove.error : save.error
  const kg = positive(value.trim())
  const submit = !!kg && isDay(date) && !busy
  const duplicate = error?.status === 400 && !!error.field("measured_on")
  const match = useRead<{ weight_entries: Measurement[] }>(
    useAccount().id,
    path + "?measured_on=" + date,
    !!duplicate && isDay(date),
    0,
  )
  const existing = match.data?.weight_entries.find(
    (item) => item.measured_on === date && item.id !== entry?.id,
  )
  return (
    <Dialog
      title={confirm ? "Delete measurement?" : entry ? "Edit measurement" : "Record weight"}
      close={() => {
        if (!busy) {
          if (error) refresh()
          close()
        }
      }}
    >
      {confirm ? (
        <div className="stack">
          <p>
            Remove {entry?.kilograms} kg recorded on {entry?.measured_on}?
          </p>
          <Failure error={error} />
          <div className="row wrap">
            <Button className="soft" disabled={busy} onClick={() => ask(false)}>
              Cancel
            </Button>
            <Button className="danger" disabled={busy} onClick={() => remove.mutate(undefined)}>
              Confirm deletion
            </Button>
          </div>
        </div>
      ) : (
        <form
          className="stack"
          onSubmit={(e) => {
            e.preventDefault()
            if (submit) save.mutate({ measured_on: date, kilograms: kg })
          }}
        >
          <Field
            label="Measured on"
            type="date"
            min="1000-01-01"
            max="9999-12-31"
            required
            value={date}
            disabled={busy}
            onChange={(e) => {
              setDate(e.target.value)
              save.reset()
            }}
          />
          <Field
            label="Weight (kg)"
            required
            inputMode="decimal"
            value={value}
            disabled={busy}
            onChange={(e) => setValue(e.target.value)}
            error={value && !kg ? "Use a positive number with up to two decimals." : undefined}
          />
          {duplicate ? (
            <>
              <p role="alert">
                This day already has a measurement. Editing it will replace this draft.
              </p>
              {existing && !match.isFetching && !match.error && (
                <Button className="soft" onClick={() => edit(existing)}>
                  Edit existing measurement · {existing.kilograms} kg
                </Button>
              )}
              <Failure error={match.error} retry={match.refetch} />
            </>
          ) : (
            <Failure error={error} />
          )}
          <Button disabled={!submit || duplicate || error?.status === 404} type="submit">
            Save weight
          </Button>
          {entry && (
            <Button className="plain" disabled={busy} onClick={() => ask(true)}>
              Delete measurement
            </Button>
          )}
        </form>
      )}
    </Dialog>
  )
}
