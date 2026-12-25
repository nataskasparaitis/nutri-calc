import { useState } from "react"
import { cache, useRead, useWrite, type Page } from "../api/client"
import { useAccount } from "../auth/session"
import { Failure } from "../api/Failure"
import { Button, Dialog, Loading } from "../ui/controls"
import { Pager } from "../ui/Pager"

type Comment = { id: number; body: string; nickname: string; created_at: string }
export function Comments({ item, path, close }: { item: string; path: string; close: () => void }) {
  const { id } = useAccount()
  const [page, select] = useState(1)
  const [body, set] = useState("")
  const result = useRead<{ comments: Comment[]; pagination: Page }>(
    id,
    path + "?page=" + page,
    true,
    0,
    5000,
  )
  const send = useWrite(path, "POST", () => {
    set("")
    select(Math.ceil(((result.data?.pagination.total_entries ?? 0) + 1) / 20))
    void cache.invalidateQueries({
      predicate: (q) => q.queryKey[0] === id && String(q.queryKey[1]).startsWith(path),
    })
  })
  const valid = !send.isPending && !!body.trim()
  return (
    <Dialog
      title={"Comments on " + item}
      close={() => {
        if (!send.isPending) close()
      }}
    >
      <div className="stack">
        {result.error ? (
          <Failure error={result.error} retry={result.refetch} />
        ) : !result.data ? (
          <Loading />
        ) : (
          <>
            {result.data.comments.length === 0 && <small>No comments yet.</small>}
            {result.data.comments.map((c) => (
              <article key={c.id} className="comment">
                <strong>{c.nickname}</strong>{" "}
                <time dateTime={c.created_at}>
                  {new Date(c.created_at).toLocaleString("en-GB")}
                </time>
                <p>{c.body}</p>
              </article>
            ))}
            <Pager page={result.data.pagination} select={select} />
          </>
        )}
        <form
          className="stack"
          onSubmit={(e) => {
            e.preventDefault()
            if (valid) send.mutate({ body: body.trim() })
          }}
        >
          <label className="field">
            Comment
            <textarea
              rows={3}
              value={body}
              required
              disabled={send.isPending}
              maxLength={2000}
              onChange={(e) => set(e.target.value)}
            />
          </label>
          <Failure error={send.error} />
          <Button type="submit" disabled={!valid}>
            Post comment
          </Button>
        </form>
      </div>
    </Dialog>
  )
}
