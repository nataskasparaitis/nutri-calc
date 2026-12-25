import { Basket } from "./Basket"
import { LinkGrocery, type Line as Item } from "./LinkGrocery"
import { Comments } from "./Comments"
import { MessageCircle } from "lucide-react"
import { useState } from "react"
import { useMutation } from "@tanstack/react-query"
import { api, cache, useRead, useWrite, type Page, type ApiError } from "../api/client"
import { useAccount } from "../auth/session"
import { Failure } from "../api/Failure"
import { Button, Field, Loading } from "../ui/controls"
import { Pager } from "../ui/Pager"

type Data = { remaining: number; items: Item[]; pagination: Page }

function Row({
  path,
  item,
  refresh,
  comment,
}: {
  comment: () => void
  path: string
  item: Item
  refresh: () => Promise<void>
}) {
  const update = useMutation<unknown, ApiError, boolean>({
    mutationFn: (purchased) => api(path + "/" + item.id, { method: "PATCH", body: { purchased } }),
    onSuccess: refresh,
    onError: (error) => {
      if (error.status === 404) void refresh()
    },
  })
  const checked = update.isPending ? update.variables : item.purchased
  return (
    <div className="grocery-line">
      <div className="row spread">
        <label className="row grocery-check">
          <input
            type="checkbox"
            className="use-label"
            checked={checked}
            disabled={update.isPending}
            onChange={(e) => update.mutate(e.target.checked)}
          />
          <span>{item.name}</span>
        </label>
        <Button aria-label={"Comments on " + item.name} className="plain" onClick={comment}>
          <MessageCircle size={19} />
        </Button>
      </div>
      <LinkGrocery path={path} item={item} refresh={refresh} />
      {update.error && (
        <div role="alert">
          Couldn’t update this item.{" "}
          <Button className="plain" onClick={() => update.mutate(update.variables!)}>
            Retry
          </Button>
        </div>
      )}
    </div>
  )
}

export function GroceryItems({ listPath }: { listPath: string }) {
  const [comment, setComment] = useState<Item>()
  const { id } = useAccount()
  const path = listPath + "/grocery_items"
  const [page, select] = useState(1)
  const [name, set] = useState("")
  const result = useRead<Data>(id, path + "?per_page=100&page=" + page, true, 0, 5000)
  function refresh() {
    return cache.invalidateQueries({
      predicate: (q) => q.queryKey[0] === id && String(q.queryKey[1]).startsWith(listPath),
    })
  }
  const add = useWrite(path, "POST", () => {
    set("")
    select(Math.ceil(((result.data?.pagination.total_entries ?? 0) + 1) / 100))
    void refresh()
  })
  const valid = !!name.trim() && !add.isPending
  return (
    <section className="card stack">
      <form
        className="row wrap grocery-form"
        onSubmit={(e) => {
          e.preventDefault()
          if (valid) add.mutate({ name: name.trim() })
        }}
      >
        <Field
          label="New item"
          placeholder="Milk, 2 cartons"
          maxLength={191}
          value={name}
          onChange={(e) => set(e.target.value)}
          disabled={add.isPending}
        />
        <Button type="submit" disabled={!valid}>
          Add to list
        </Button>
      </form>
      <Basket path={listPath} />
      <Failure error={add.error} />
      {result.isPending && <Loading />}
      <Failure error={result.error} retry={refresh} />
      {result.data && (
        <>
          {result.data.pagination.total_pages > 1 && (
            <small role="status">
              {result.data.remaining} left on the whole list · Showing page{" "}
              {result.data.pagination.current_page} of {result.data.pagination.total_pages}
            </small>
          )}
          {[false, true].map((purchased) => {
            const items = result.data.items.filter((i) => i.purchased === purchased)
            if (!items.length && purchased) return null
            return (
              <section className="grocery-group" key={String(purchased)}>
                <h2>
                  {purchased ? "Purchased" : "To buy"} · {items.length}
                </h2>
                {!items.length && (
                  <p>
                    {!result.data.pagination.total_entries
                      ? "Add your first item above."
                      : result.data.remaining === 0
                        ? "Everything checked off."
                        : "Nothing left on this page. Check the other pages."}
                  </p>
                )}
                {items.map((item) => (
                  <Row
                    comment={() => setComment(item)}
                    key={item.id}
                    path={path}
                    item={item}
                    refresh={refresh}
                  />
                ))}
              </section>
            )
          })}
          <Pager page={result.data.pagination} select={select} />
        </>
      )}
      {comment && (
        <Comments
          path={path + "/" + comment.id + "/comments"}
          item={comment.name}
          close={() => setComment(undefined)}
        />
      )}
    </section>
  )
}
