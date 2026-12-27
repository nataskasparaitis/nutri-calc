import { Checkout, type Selection } from "./Checkout"
import { TripHistory } from "./TripHistory"
import { Basket } from "./Basket"
import { LinkGrocery, type Line as Item } from "./LinkGrocery"
import { Comments } from "./Comments"
import { LineEditor, RemovedLine } from "./LineEditor"
import { MessageCircle, Pencil, Plus } from "lucide-react"
import { useState } from "react"
import { useMutation } from "@tanstack/react-query"
import { api, cache, useRead, useWrite, type Page, type ApiError } from "../api/client"
import { useAccount } from "../auth/session"
import { Failure } from "../api/Failure"
import { Button, Field, Loading } from "../ui/controls"
import { Pager } from "../ui/Pager"

type Data = { checkout: Selection; remaining: number; items: Item[]; pagination: Page }

function Row({
  path,
  item,
  refresh,
  comment,
  edit,
}: {
  edit: () => void
  comment: () => void
  path: string
  item: Item
  refresh: () => Promise<void>
}) {
  const update = useMutation<unknown, ApiError, boolean>({
    mutationKey: [path, "check"],
    mutationFn: (purchased) =>
      api(path + "/" + item.id, { method: "PATCH", body: { purchased, revision: item.revision } }),
    onSuccess: refresh,
    onError: (error) => {
      if (error.status === 404 || error.status === 409 || error.uncertain) void refresh()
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
        <Button className="plain" aria-label={"Edit " + item.name} onClick={edit}>
          <Pencil size={18} />
        </Button>
        <Button aria-label={"Comments on " + item.name} className="plain" onClick={comment}>
          <MessageCircle size={19} />
          {item.discussion?.count}
        </Button>
      </div>
      {item.purchased && (
        <small className="checked-by">
          {item.checked_by
            ? "Checked by " + item.checked_by
            : "Buyer unknown. Uncheck and check again to include this in your trip."}
        </small>
      )}
      {item.discussion?.preview && <p className="line-comment">{item.discussion.preview}</p>}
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

export function GroceryItems({ listPath, revision }: { listPath: string; revision?: string }) {
  const [historyVersion, resetHistory] = useState(0)
  const [editing, edit] = useState<Item>()
  const [showPurchased, togglePurchased] = useState(true)
  const [removed, remember] = useState<Item[]>([])
  const [comment, setComment] = useState<Item>()
  const { id } = useAccount()
  const path = listPath + "/grocery_items"
  const [page, select] = useState(1)
  const [name, set] = useState("")
  const result = useRead<Data>(id, path + "?per_page=100&page=" + page, true, 0, 60000, revision)
  function refresh() {
    return cache.invalidateQueries({
      predicate: (q) => q.queryKey[0] === id && q.queryKey[1] === listPath,
    })
  }
  const add = useWrite(path, "POST", () => {
    set("")
    select(Math.ceil(((result.data?.pagination.total_entries ?? 0) + 1) / 100))
    void refresh()
  })
  const valid = !!name.trim() && !add.isPending
  return (
    <>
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
          <Button icon={Plus} type="submit" disabled={!valid}>
            Add to list
          </Button>
        </form>
        {removed.map((item) => (
          <RemovedLine
            key={item.id}
            path={path}
            item={item}
            done={() => {
              remember((lines) => lines.filter((line) => line.id !== item.id))
              void refresh()
            }}
          />
        ))}
        <Basket path={listPath} revision={revision} />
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
                    {purchased ? (
                      <Button
                        className="plain"
                        aria-expanded={showPurchased}
                        onClick={() => togglePurchased(!showPurchased)}
                      >
                        Purchased · {items.length}{" "}
                        <span aria-hidden="true">{showPurchased ? "−" : "+"}</span>
                      </Button>
                    ) : (
                      <>To buy · {items.length}</>
                    )}
                  </h2>
                  {!items.length && (
                    <p>
                      {!result.data.pagination.total_entries
                        ? "Nothing left to buy. Add an item whenever you need it."
                        : result.data.remaining === 0
                          ? "Everything checked off."
                          : "Nothing left on this page. Check the other pages."}
                    </p>
                  )}
                  {(!purchased || showPurchased) &&
                    items.map((item) => (
                      <Row
                        edit={() => edit(item)}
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
            <Checkout
              listPath={listPath}
              selection={result.data.checkout}
              busy={result.isFetching || result.isPlaceholderData || !!result.error}
              refresh={refresh}
              completed={() => {
                select(1)
                resetHistory((n) => n + 1)
              }}
            />
            <Pager page={result.data.pagination} select={select} />
          </>
        )}
        {editing && (
          <LineEditor
            item={editing}
            path={path}
            close={() => {
              edit(undefined)
              void refresh()
            }}
            done={(line) => {
              if (line.removed_at) {
                remember((lines) => [line, ...lines])
                if (page > 1 && result.data?.items.length === 1) select(page - 1)
              }
              edit(undefined)
              void refresh()
            }}
          />
        )}
        {comment && (
          <Comments
            path={path + "/" + comment.id + "/comments"}
            item={comment.name}
            close={() => {
              setComment(undefined)
              void refresh()
            }}
          />
        )}
      </section>
      <TripHistory key={historyVersion} listPath={listPath} revision={revision} />
    </>
  )
}
