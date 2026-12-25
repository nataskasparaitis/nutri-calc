import { Download, Trash2 } from "lucide-react"
import { useEffect, useRef, useState } from "react"
import { api, ApiError, downloadFile, useWrite } from "../api/client"
import { Button, Confirm } from "../ui/controls"
import { Failure } from "../api/Failure"
import { useAccount, type User } from "./session"

function ExportData() {
  const { id } = useAccount()
  const [state, set] = useState<"idle" | "fetching" | "sent" | "error">("idle")
  const controller = useRef<AbortController | null>(null)
  useEffect(() => () => controller.current?.abort(), [])
  async function download() {
    if (controller.current) return
    const active = new AbortController()
    controller.current = active
    set("fetching")
    try {
      const file = await downloadFile("users/" + id + "/export", active.signal)
      if (active.signal.aborted) return
      if (!file.type.startsWith("application/json") || !file.size) throw Error()
      const url = URL.createObjectURL(file)
      try {
        const link = document.createElement("a")
        link.href = url
        link.download = file instanceof File ? file.name : "nutri-calc.json"
        document.body.append(link)
        try {
          link.click()
        } finally {
          link.remove()
        }
        set("sent")
      } finally {
        window.setTimeout(() => URL.revokeObjectURL(url), 1000)
      }
    } catch {
      if (!active.signal.aborted) set("error")
    } finally {
      controller.current = null
    }
  }
  return (
    <div className="stack">
      <small>
        This JSON file includes personal information and diary records. Store it somewhere private.
      </small>
      <Button
        icon={Download}
        className="soft"
        disabled={state === "fetching"}
        onClick={() => void download()}
      >
        {state === "fetching" ? "Preparing download…" : "Download my data"}
      </Button>
      {state === "sent" && <p role="status">Download requested. Check your downloads.</p>}
      {state === "error" && <p role="alert">Couldn’t download the file. Try again.</p>}
    </div>
  )
}

export function AccountData({ exit }: { exit: () => void }) {
  const user = useAccount()
  const [confirm, show] = useState(false)
  const [checking, set] = useState(false)
  const [status, notify] = useState("")
  const remove = useWrite<void>("users/" + user.id, "DELETE", exit)
  const busy = checking || remove.isPending
  async function reconcile() {
    set(true)
    try {
      const { user: current } = await api<{ user: User }>("session")
      if (current.id !== user.id) {
        exit()
        return
      }
      remove.reset()
      notify("Your account is still active. Confirm again to delete it.")
    } catch (e) {
      if (e instanceof ApiError && e.status === 401) exit()
      else notify("Couldn’t check your account. Check your connection before trying again.")
    } finally {
      set(false)
    }
  }
  return (
    <section className="card stack">
      <h2>Personal data</h2>
      <ExportData />
      <div className="account-removal">
        <Button icon={Trash2} className="plain" onClick={() => show(true)}>
          Delete account
        </Button>
        <p className="small muted">Permanently removes your account and personal records.</p>
      </div>
      {confirm && (
        <Confirm
          title="Permanently delete account?"
          action={remove.error?.uncertain ? "Check account status" : "Permanently delete"}
          busy={busy}
          cancel={() => show(false)}
          confirm={() => {
            if (remove.error?.uncertain) void reconcile()
            else {
              notify("")
              remove.mutate(undefined)
            }
          }}
        >
          <p>
            This will permanently delete {user.email}, including your diary, measurements, recipes
            and lists you own. Catalog foods may remain. This cannot be undone.
          </p>
          <p>Cancel to download your data first.</p>
          <Failure error={remove.error} />
          {status && <p role="status">{status}</p>}
        </Confirm>
      )}
    </section>
  )
}
