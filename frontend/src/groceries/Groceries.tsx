import { Invitations } from "./Invitations"
import { GroceryItems } from "./GroceryItems"
import "./groceries.css"
import { Members } from "./Members"
import { useState } from "react"
import { Link, useNavigate, useParams, useSearchParams } from "react-router-dom"
import { ChevronRight, ShoppingBasket, Plus, Pencil, Trash2, ArrowLeft } from "lucide-react"
import { cache, useRead, useWrite, type Page } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { Button, Loading, Empty, Dialog, Confirm, Field } from "../ui/controls"
import { Pager } from "../ui/Pager"
import { pageNumber, withPage } from "../ui/pageParams"

type List = { id: number; user_id: number; name: string }
const path = "grocery_lists"

function ListForm({ list, close }: { list?: List; close: () => void }) {
  const { id } = useAccount()
  const navigate = useNavigate()
  const [name, set] = useState(list?.name ?? "")
  const save = useWrite<{ list: List }>(
    list ? path + "/" + list.id : path,
    list ? "PATCH" : "POST",
    (result) => {
      void cache.invalidateQueries({ queryKey: [id] })
      close()
      if (!list) void navigate("/groceries/" + result.list.id)
    },
  )
  const valid = name.trim() && name.trim() !== list?.name && !save.isPending
  return (
    <Dialog
      title={list ? "Rename list" : "New grocery list"}
      close={() => {
        if (!save.isPending) close()
      }}
    >
      <form
        className="stack"
        onSubmit={(e) => {
          e.preventDefault()
          if (valid) save.mutate({ name: name.trim() })
        }}
      >
        <Field
          label="List name"
          placeholder="Home groceries"
          hint={list ? undefined : "Use this list on your own or invite a group after creating it."}
          required
          maxLength={120}
          value={name}
          onChange={(e) => set(e.target.value)}
        />
        <Failure error={save.error} />
        <Button type="submit" disabled={!valid}>
          {list ? "Save name" : "Create list"}
        </Button>
      </form>
    </Dialog>
  )
}

function Index() {
  const [params, update] = useSearchParams()
  const { id } = useAccount()
  const [creating, show] = useState(false)
  const result = useRead<{ lists: List[]; pagination: Page }>(
    id,
    path + "?page=" + pageNumber(params),
    true,
    0,
  )
  return (
    <>
      <div className="row wrap spread">
        <h1>Grocery lists</h1>
        <Button icon={Plus} onClick={() => show(true)}>
          New list
        </Button>
      </div>
      <Invitations>
        {result.data?.lists.length === 0 && (
          <Empty title="No lists here yet">
            <p>Create a list for yourself or a group. Reuse it every time you shop.</p>
          </Empty>
        )}
      </Invitations>
      {creating && <ListForm close={() => show(false)} />}
      {result.isPending ? (
        <Loading />
      ) : result.error ? (
        <Failure error={result.error} retry={result.refetch} />
      ) : (
        <>
          {result.data.lists.map((list) => (
            <Link className="card row spread" key={list.id} to={"/groceries/" + list.id}>
              <div className="row">
                <ShoppingBasket />
                <span>
                  {list.name}
                  <br />
                  <small>{list.user_id === id ? "Your list" : "Shared with you"}</small>
                </span>
              </div>
              <ChevronRight />
            </Link>
          ))}
          <Pager
            page={result.data.pagination}
            select={(page) => void update(withPage(params, page))}
          />
        </>
      )}
    </>
  )
}

function Owner({ list }: { list: List }) {
  const navigate = useNavigate()
  const user = useAccount()
  const [action, show] = useState<"rename" | "delete">()
  const remove = useWrite(path + "/" + list.id, "DELETE", () => {
    void cache.invalidateQueries({ queryKey: [user.id], refetchType: "none" })
    void navigate("/groceries", { replace: true })
  })
  return (
    <details className="list-options">
      <summary>List options</summary>
      <div className="row wrap">
        <Button icon={Pencil} className="soft" onClick={() => show("rename")}>
          Rename
        </Button>
        <Button icon={Trash2} className="plain" onClick={() => show("delete")}>
          Delete list
        </Button>
        {action === "rename" && <ListForm list={list} close={() => show(undefined)} />}
        {action === "delete" && (
          <Confirm
            title="Delete grocery list?"
            action="Delete for everyone"
            busy={remove.isPending}
            cancel={() => show(undefined)}
            confirm={() => remove.mutate(undefined)}
          >
            <p>
              Delete {list.name}, all its items, comments and purchase history for everyone on the
              list?
            </p>
            <Failure error={remove.error} />
          </Confirm>
        )}
      </div>
    </details>
  )
}

function Details({ id }: { id: string }) {
  const user = useAccount()
  const valid = /^[1-9]\d*$/.test(id) && Number.isSafeInteger(Number(id))
  const result = useRead<{ list: List; revision: string }>(user.id, path + "/" + id, valid, 0, 5000)
  const list = result.data?.list
  return (
    <>
      <Link className="icon-link" to="/groceries">
        <ArrowLeft aria-hidden="true" size={18} />
        All grocery lists
      </Link>
      {!valid || result.error?.status === 404 ? (
        <Empty title="List unavailable">
          <p>It may have been deleted or you may no longer have access.</p>
        </Empty>
      ) : result.error && !list ? (
        <Failure error={result.error} retry={result.refetch} />
      ) : !list ? (
        <Loading />
      ) : (
        <>
          <div className="row wrap spread">
            <h1>{list.name}</h1>
            <Members path={path + "/" + id} owner={list.user_id === user.id} />
          </div>
          {result.error && <Failure error={result.error} retry={result.refetch} />}
          <GroceryItems listPath={path + "/" + id} revision={result.data?.revision} />
          {list.user_id === user.id && <Owner list={list} />}
        </>
      )}
    </>
  )
}
export function Groceries() {
  const { id } = useParams()
  return <div className="narrow stack">{id ? <Details key={id} id={id} /> : <Index />}</div>
}
