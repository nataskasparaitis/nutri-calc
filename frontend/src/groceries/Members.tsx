import { Users } from "lucide-react"
import { useState } from "react"
import { useNavigate } from "react-router-dom"
import { cache, useRead, useWrite, type Page } from "../api/client"
import { useAccount } from "../auth/session"
import { Failure } from "../api/Failure"
import { Button, Field, Loading, Confirm, Dialog } from "../ui/controls"
import { Pager } from "../ui/Pager"

type Member = { id: number; nickname: string }
export function Members({ path, owner }: { path: string; owner: boolean }) {
  const [open, show] = useState(false)
  return (
    <>
      <Button icon={Users} className="soft" onClick={() => show(true)}>
        {owner ? "Share list" : "Members"}
      </Button>
      {open && (
        <Dialog title="List members" close={() => show(false)}>
          <People path={path + "/members"} owner={owner} />
        </Dialog>
      )}
    </>
  )
}
function People({ path, owner }: { path: string; owner: boolean }) {
  const user = useAccount()
  const navigate = useNavigate()
  const [page, select] = useState(1)
  const [nickname, set] = useState("")
  const [selected, choose] = useState<Member>()
  const result = useRead<{ members: Member[]; pagination: Page }>(
    user.id,
    path + "?page=" + page,
    true,
    0,
    8000,
  )
  function refresh() {
    void cache.invalidateQueries({
      predicate: (q) =>
        q.queryKey[0] === user.id && String(q.queryKey[1]).startsWith("grocery_lists"),
    })
  }
  const share = useWrite(path, "POST", () => {
    set("")
    refresh()
  })
  const remove = useWrite(path + "/" + selected?.id, "DELETE", () => {
    choose(undefined)
    if (!owner) void navigate("/groceries", { replace: true })
    else if (result.data?.members.length === 1 && page > 1) select(page - 1)
    refresh()
  })
  const error = share.error
  return (
    <div className="stack">
      {owner && (
        <form
          className="stack"
          onSubmit={(e) => {
            e.preventDefault()
            if (!share.isPending && nickname.trim()) share.mutate({ nickname: nickname.trim() })
          }}
        >
          <Field
            label="Exact nickname"
            autoComplete="off"
            disabled={share.isPending}
            value={nickname}
            maxLength={20}
            onChange={(e) => {
              share.reset()
              set(e.target.value)
            }}
            hint="Members can see and update this list."
          />
          {error?.status === 404 ? (
            <p role="alert">No account found. Check the exact nickname.</p>
          ) : error?.status === 400 ? (
            <p role="alert">That person already has access.</p>
          ) : (
            <Failure error={error} />
          )}
          <Button type="submit" disabled={!nickname.trim() || share.isPending}>
            Share
          </Button>
        </form>
      )}
      {result.error ? (
        <Failure error={result.error} retry={refresh} />
      ) : !result.data ? (
        <Loading />
      ) : (
        <>
          {result.data.members.length === 0 && <p>No members yet.</p>}
          {result.data.members.map((m) => (
            <div className="row spread" key={m.id}>
              <strong>{m.nickname}</strong>
              {(owner || user.nickname === m.nickname) && (
                <Button
                  className="plain"
                  onClick={() => {
                    remove.reset()
                    choose(m)
                  }}
                >
                  {owner ? "Remove access" : "Leave list"}
                </Button>
              )}
            </div>
          ))}
          <Pager page={result.data.pagination} select={select} />
        </>
      )}
      {selected && (
        <Confirm
          title={owner ? "Remove access?" : "Leave list?"}
          action={owner ? "Remove" : "Leave"}
          cancel={() => choose(undefined)}
          busy={remove.isPending}
          confirm={() => remove.mutate(undefined)}
        >
          <p>
            {owner
              ? selected.nickname + " will lose access to this list."
              : "You will need the owner to share the list with you again."}
          </p>
          <Failure error={remove.error} />
        </Confirm>
      )}
    </div>
  )
}
