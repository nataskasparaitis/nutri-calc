import { useState } from "react"
import { useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { Button, Dialog, Field } from "../ui/controls"
import type { Line } from "./LinkGrocery"

type Props = { item: Line; path: string; done: (item: Line) => void }
export function LineEditor({ item, path, done, close }: Props & { close: () => void }) {
  const [name, set] = useState(item.name)
  const request = useWrite<{ item: Line }>(path + "/" + item.id, "PATCH", (result) =>
    done(result.item),
  )
  const valid = name.trim() && name.trim() !== item.name && !request.isPending
  const stale = request.error?.status === 409 || request.error?.status === 404
  return (
    <Dialog
      title="Edit grocery item"
      close={() => {
        if (!request.isPending) close()
      }}
    >
      {stale ? (
        <p role="alert">This item changed. Close and reopen it to see the latest version.</p>
      ) : (
        <form
          className="stack"
          onSubmit={(e) => {
            e.preventDefault()
            if (valid) request.mutate({ name: name.trim(), revision: item.revision })
          }}
        >
          <Field
            label="Item name"
            value={name}
            onChange={(e) => set(e.target.value)}
            maxLength={191}
            disabled={request.isPending}
          />
          <Button type="submit" disabled={!valid}>
            Save changes
          </Button>
          <Button
            className="plain"
            type="button"
            disabled={request.isPending}
            onClick={() => request.mutate({ removed: true, revision: item.revision })}
          >
            Remove from list
          </Button>
          <Failure error={request.error} />
        </form>
      )}
    </Dialog>
  )
}

export function RemovedLine({ path, item, done }: Props) {
  const undo = useWrite<{ item: Line }>(path + "/" + item.id, "PATCH", (result) =>
    done(result.item),
  )
  return (
    <div>
      <div className="row wrap spread" role="status">
        <span>Removed {item.name}</span>
        <Button
          className="soft"
          disabled={undo.isPending}
          onClick={() => undo.mutate({ removed: false, revision: item.revision })}
        >
          Undo
        </Button>
        <Button className="plain" onClick={() => done(item)} disabled={undo.isPending}>
          Dismiss
        </Button>
      </div>
      <Failure error={undo.error} />
    </div>
  )
}
