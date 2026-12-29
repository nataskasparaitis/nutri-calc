import { Pencil, Trash2 } from "lucide-react"
import { Link } from "react-router-dom"
import "./rowActions.css"

type Props = {
  name: string
  edit: string | (() => void)
  remove: () => void
  busy?: boolean
}

export function RowActions({ name, edit, remove, busy }: Props) {
  const pencil = <Pencil size={18} aria-hidden="true" />
  const diary = typeof edit === "string"
  return (
    <div className="row-actions">
      {diary ? (
        <Link
          className="entry-icon edit-icon"
          to={edit}
          title="Edit portion"
          aria-label="Edit portion"
          aria-description={name}
          aria-disabled={busy}
          onClick={(e) => {
            if (busy) e.preventDefault()
          }}
        >
          {pencil}
        </Link>
      ) : (
        <button
          type="button"
          className="entry-icon edit-icon"
          title="Edit ingredient"
          aria-label={"Edit " + name}
          onClick={edit}
        >
          {pencil}
        </button>
      )}
      <button
        className="entry-icon delete-icon"
        type="button"
        aria-label={"Remove " + name + (diary ? " from diary" : " from recipe")}
        title={diary ? "Remove entry" : "Remove ingredient"}
        disabled={busy}
        onClick={remove}
      >
        <Trash2 size={18} aria-hidden="true" />
      </button>
    </div>
  )
}
