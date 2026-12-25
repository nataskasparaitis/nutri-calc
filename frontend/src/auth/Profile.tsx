import { Pencil, LogOut } from "lucide-react"
import { AccountData } from "./AccountData"
import { Sessions } from "./Sessions"
import { useState } from "react"
import { useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount, type User } from "../auth/session"
import { Button, Field, Dialog, Confirm, Unsaved, Problem } from "../ui/controls"

type Actions = { refresh: () => void; exit: () => void; update: (user: User) => void }

export function Profile({ exit, update, refresh }: Actions) {
  const user = useAccount()
  const [editing, edit] = useState(false)
  const [notice, setNotice] = useState("")
  const logout = useWrite<void>("session", "DELETE", exit)
  return (
    <div className="narrow stack">
      <h1>Account</h1>
      <section className="card stack">
        <h2>{user.nickname}</h2>
        <p>
          {user.email}
          {user.admin && " · Administrator"}
        </p>
        {notice && <p role="status">{notice}</p>}
        <div className="row wrap">
          <Button
            icon={Pencil}
            onClick={() => {
              setNotice("")
              edit(true)
            }}
          >
            Edit profile
          </Button>
          <Button
            icon={LogOut}
            className="plain"
            disabled={logout.isPending}
            onClick={() => logout.mutate(undefined)}
          >
            Sign out
          </Button>
        </div>
        <Failure error={logout.error} />
      </section>
      <Sessions exit={exit} />
      <AccountData exit={exit} />
      {editing && (
        <EditProfile
          refresh={refresh}
          close={() => edit(false)}
          done={(next) => {
            edit(false)
            update(next)
            setNotice("Profile updated.")
          }}
        />
      )}
    </div>
  )
}

function EditProfile({
  done,
  close,
  refresh,
}: {
  refresh: () => void
  done: (next: User) => void
  close: () => void
}) {
  const user = useAccount()
  const [nickname, setNickname] = useState(user.nickname)
  const [email, setEmail] = useState(user.email)
  const [password, setPassword] = useState("")
  const [discard, ask] = useState(false)
  const changedEmail = email.trim().toLowerCase() !== user.email
  const sensitive = changedEmail || !!password
  const changedName = nickname.trim() !== user.nickname
  const dirty = sensitive || changedName
  const save = useWrite<{ user: User }>("users/" + user.id, "PATCH", (result) => done(result.user))
  function cancel() {
    if (save.isPending) return
    if (dirty) ask(true)
    else close()
  }
  return (
    <>
      <Unsaved dirty={dirty} />
      <Dialog title="Edit profile" close={cancel}>
        <form
          className="stack"
          onSubmit={(e) => {
            e.preventDefault()
            if (!dirty || save.isPending || save.error?.uncertain) return
            const fields = new FormData(e.currentTarget)
            save.mutate({
              ...(changedName && { nickname: nickname.trim() }),
              ...(changedEmail && { email: email.trim() }),
              ...(password && { password }),
              ...(sensitive && { current_password: fields.get("current_password") }),
            })
          }}
        >
          <Field
            label="Nickname"
            autoComplete="nickname"
            value={nickname}
            onChange={(e) => setNickname(e.target.value)}
            required
            minLength={3}
            maxLength={20}
            pattern="[a-zA-Z0-9_.\-]{3,20}"
            hint="3–20 letters (A–Z), digits, dots, dashes or underscores."
            error={save.error?.field("nickname")}
          />
          <Field
            label="Email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            type="email"
            required
            autoComplete="username"
            maxLength={254}
            error={save.error?.field("email")}
          />
          <Field
            label="New password (optional)"
            type="password"
            autoComplete="new-password"
            value={password}
            minLength={12}
            onChange={(e) => setPassword(e.target.value)}
            hint="Use at least 12 characters. Changing your password ends all other sessions."
          />
          {sensitive && (
            <Field
              name="current_password"
              label="Current password"
              type="password"
              autoComplete="current-password"
              required
            />
          )}
          {save.error?.status === 403 ? (
            <Problem>Check your current password and try again.</Problem>
          ) : (
            <Failure error={save.error} />
          )}
          {save.error?.uncertain && (
            <Button className="soft" onClick={refresh}>
              Reload profile and discard draft
            </Button>
          )}
          <Button type="submit" disabled={!dirty || save.isPending || save.error?.uncertain}>
            Save profile
          </Button>
        </form>
      </Dialog>
      {discard && (
        <Confirm
          title="Discard profile changes?"
          action="Discard"
          confirm={close}
          cancel={() => ask(false)}
        >
          <p>Your edits have not been saved.</p>
        </Confirm>
      )}
    </>
  )
}
