import { portionLabel } from "./portionLabel"
import { useState } from "react"
import { useMutation } from "@tanstack/react-query"
import { Link } from "react-router-dom"
import { Copy } from "lucide-react"
import { api, cache, type ApiError } from "../api/client"
import { useAccount } from "../auth/session"
import { Button, Field, Dialog } from "../ui/controls"
import { isDay, localDay, shift } from "./date"
import { entryName, type Entry } from "./model"

type Props = { day: string; entry?: Entry; disabled?: boolean }

export function CopyAction(props: Props) {
  const [open, setOpen] = useState(false)
  const label = props.entry ? "Copy portion" : "Copy day"
  return (
    <>
      <Button disabled={props.disabled} className="plain" onClick={() => setOpen(true)}>
        <Copy size={17} />
        {label}
      </Button>
      {open && <CopyForm {...props} title={label} close={() => setOpen(false)} />}
    </>
  )
}

function CopyForm({ day, entry, title, close }: Props & { title: string; close: () => void }) {
  const { id } = useAccount()
  const [from, setFrom] = useState(day === localDay() && !entry ? shift(day, -1) : day)
  const [to, setTo] = useState(localDay())
  const path = "users/" + id + "/food_log_entries/" + (entry ? entry.id + "/duplicate" : "copy_day")
  const operation = [id, "pending-copy", path, from, to]
  const request = useMutation<{ entry_ids: number[] }, ApiError>({
    mutationFn: () => {
      const key =
        cache.getQueryData<string>(operation) ??
        Array.from(crypto.getRandomValues(new Uint32Array(4))).join("-")
      cache.setQueryData(operation, key)
      return api(path, { method: "POST", body: entry ? { to } : { from, to }, idempotencyKey: key })
    },
    onSuccess: () => {
      cache.removeQueries({ queryKey: operation, exact: true })
      void cache.invalidateQueries({ queryKey: [id] })
    },
    onError: (e) => {
      if (!e.uncertain) cache.removeQueries({ queryKey: operation, exact: true })
    },
  })
  const count = request.data?.entry_ids.length
  const locked = request.isPending || request.error?.uncertain
  const same = !entry && to === from
  const valid = !same && isDay(from) && isDay(to)
  const bounds = { type: "date", min: "1000-01-01", max: "9999-12-31" }
  return (
    <Dialog
      title={title}
      close={() => {
        if (!request.isPending) close()
      }}
    >
      {count !== undefined ? (
        <div className="stack">
          <p role="status">
            {count === 0
              ? "Nothing logged on " + from + ". No entries were added."
              : count + " " + (count === 1 ? "entry" : "entries") + " added to " + to + "."}
          </p>
          {count > 0 && (
            <Link className="btn" onClick={close} to={"/?date=" + to}>
              View updated day
            </Link>
          )}
          <Button className="plain" onClick={close}>
            Done
          </Button>
        </div>
      ) : (
        <form
          className="stack"
          onSubmit={(e) => {
            e.preventDefault()
            if (valid && !request.isPending) request.mutate()
          }}
        >
          <div className="stack">
            {entry ? (
              <p>
                {entryName(entry)} · {portionLabel(entry)} · {from}
              </p>
            ) : (
              <Field
                disabled={locked}
                {...bounds}
                label="Copy from"
                value={from}
                onChange={(e) => setFrom(e.target.value)}
              />
            )}
            <Field
              disabled={locked}
              {...bounds}
              label="Copy to"
              value={to}
              onChange={(e) => setTo(e.target.value)}
            />
          </div>
          <p className="muted">
            {entry
              ? "This adds another portion"
              : "Every portion from the selected day will be added"}{" "}
            alongside existing entries. Meals and original nutrition stay the same.
          </p>
          {same && <p role="alert">Choose two different days.</p>}
          {request.error && (
            <p role="alert">
              {request.error.uncertain
                ? "The copy may have succeeded. Retry here to confirm without adding it twice."
                : request.error.message}
            </p>
          )}
          <Button type="submit" disabled={!valid || request.isPending}>
            {request.isPending
              ? "Copying…"
              : request.error?.uncertain
                ? "Retry copy"
                : entry
                  ? "Add a copy"
                  : "Copy all entries"}
          </Button>
        </form>
      )}
    </Dialog>
  )
}
