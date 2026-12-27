import { Check, Mail, X } from "lucide-react"
import { type ReactNode, useState } from "react"
import { useNavigate } from "react-router-dom"
import { useMutation } from "@tanstack/react-query"
import { api, cache, useRead, type ApiError, type Page } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Button } from "../ui/controls"
import { Pager } from "../ui/Pager"

type Invitation = { id: number; name: string; owner: string }
type Inbox = { invitations: Invitation[]; pagination: Page }
const path = "grocery_invitations"

function InvitationCard({ invite, refresh }: { invite: Invitation; refresh: () => void }) {
  const navigate = useNavigate()
  const reply = useMutation<{ list_id: number } | undefined, ApiError, boolean>({
    mutationFn: (accept) =>
      api(
        path + "/" + invite.id,
        accept ? { method: "PATCH", body: { accept: true } } : { method: "DELETE" },
      ),
    onSuccess: (result) => {
      refresh()
      if (result) {
        void navigate("/groceries/" + result.list_id)
      }
    },
    onError: (error) => {
      if (error.status === 404 || error.uncertain) refresh()
    },
  })
  return (
    <article className="card stack invitation">
      <div>
        <h3>{invite.name}</h3>
        <p>{invite.owner} invited you to their grocery group.</p>
      </div>
      <div className="row wrap">
        <Button icon={Check} disabled={reply.isPending} onClick={() => reply.mutate(true)}>
          Accept
        </Button>
        <Button
          icon={X}
          className="plain"
          disabled={reply.isPending}
          onClick={() => reply.mutate(false)}
        >
          Decline
        </Button>
      </div>
      <Failure error={reply.error} />
    </article>
  )
}

export function Invitations({ children }: { children: ReactNode }) {
  const { id } = useAccount()
  const [page, select] = useState(1)
  const result = useRead<Inbox>(id, path + "?page=" + page, true, 0, 10000)
  function refresh() {
    if (result.data?.invitations.length === 1 && page > 1) select(page - 1)
    void cache.invalidateQueries({
      queryKey: [id],
      predicate: (q) => String(q.queryKey[1]).startsWith("grocery_"),
    })
  }
  if (result.error) return <Failure error={result.error} retry={refresh} />
  if (!result.data) return null
  if (!result.data.invitations.length && page === 1) return children
  return (
    <section className="stack">
      <h2 className="row">
        <Mail size={21} aria-hidden="true" /> Invitations
      </h2>
      {result.data?.invitations.map((invite) => (
        <InvitationCard key={invite.id} invite={invite} refresh={refresh} />
      ))}
      {result.data && <Pager page={result.data.pagination} select={select} />}
    </section>
  )
}
