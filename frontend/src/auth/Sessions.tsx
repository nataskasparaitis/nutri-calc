import { MonitorSmartphone } from "lucide-react"
import { useState } from "react"
import { useRead, useWrite, cache, type Page } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "./session"
import { Button, Confirm, Loading } from "../ui/controls"
import { Pager } from "../ui/Pager"

type Session = {
  id: number
  ip_address: string
  user_agent: string | null
  current: boolean
  created_at: string
}
type Data = { sessions: Session[]; pagination: Page }
function device(agent: string | null) {
  const s = agent ?? ""
  const os = s.match(/iPhone|iPad|Android|Windows|Macintosh|Linux/i)?.[0]
  const browser = /Edg/.test(s)
    ? "Edge"
    : /Firefox|FxiOS/.test(s)
      ? "Firefox"
      : /Chrome|CriOS/.test(s)
        ? "Chrome"
        : /Safari/.test(s)
          ? "Safari"
          : "Browser"
  return os ? browser + " on " + os : s.slice(0, 90) || "Unknown device"
}

export function Sessions({ exit }: { exit: () => void }) {
  const [open, show] = useState(false)
  const [page, select] = useState(1)
  const [target, set] = useState<Session | "all">()
  const user = useAccount()
  const path = "users/" + user.id + "/sessions"
  const result = useRead<Data>(user.id, path + "?page=" + page, open, 0)
  const rows = result.data?.sessions
  function refresh() {
    set(undefined)
    if (page > 1 && rows?.length === 1) select(page - 1)
    void cache.invalidateQueries({
      predicate: (q) => q.queryKey[0] === user.id && String(q.queryKey[1]).startsWith(path),
    })
  }
  const everyone = target === "all"
  const remove = useWrite<void>(
    path + (target && !everyone ? "/" + target.id : ""),
    "DELETE",
    () => {
      if (everyone || target?.current) exit()
      else refresh()
    },
  )
  function choose(value: Session | "all") {
    remove.reset()
    set(value)
  }
  return (
    <section className="card stack">
      <div className="row spread wrap">
        <h2>Signed-in devices</h2>
        <Button
          icon={MonitorSmartphone}
          className="soft"
          aria-expanded={open}
          onClick={() => show(!open)}
        >
          {open ? "Hide sessions" : "Manage sessions"}
        </Button>
      </div>
      {open &&
        (result.error ? (
          <Failure error={result.error} retry={result.refetch} />
        ) : !result.data ? (
          <Loading />
        ) : (
          <>
            {rows?.map((session) => (
              <div key={session.id} className="row wrap spread">
                <div>
                  <strong>{session.current ? "This session" : device(session.user_agent)}</strong>
                  <p className="small">
                    {session.current && device(session.user_agent) + " · "}
                    {session.ip_address || "IP unavailable"}
                  </p>
                  <small>Started {new Date(session.created_at).toLocaleString("en-GB")}</small>
                </div>
                <Button className="plain" onClick={() => choose(session)}>
                  {session.current ? "End this session" : "End session"}
                </Button>
              </div>
            ))}
            {!rows?.length && <p>No sessions on this page.</p>}
            <Pager page={result.data.pagination} select={select} />
            <Button className="soft" onClick={() => choose("all")}>
              End all sessions
            </Button>
          </>
        ))}
      {target && (
        <Confirm
          title={
            everyone
              ? "End every session?"
              : target.current
                ? "End this session?"
                : "End another session?"
          }
          action={remove.error?.status === 404 ? "Refresh sessions" : "Confirm"}
          busy={remove.isPending}
          cancel={() => set(undefined)}
          confirm={() => {
            if (remove.error?.status === 404) refresh()
            else remove.mutate(undefined)
          }}
        >
          <p>
            {everyone
              ? "You will be signed out on every device, including this one."
              : target.current
                ? "You will be signed out in this browser and its other tabs."
                : "End " +
                  device(target.user_agent) +
                  " at " +
                  target.ip_address +
                  "? This browser stays signed in."}
          </p>
          {remove.error?.status === 404 ? (
            <p role="status">That session has already ended.</p>
          ) : (
            <Failure error={remove.error} />
          )}
        </Confirm>
      )}
    </section>
  )
}
