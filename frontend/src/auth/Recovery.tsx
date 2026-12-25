import { useState, type SubmitEvent } from "react"
import { clearPrivate, useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { Button, Field, Problem } from "../ui/controls"

export function Recovery({ back }: { back: () => void }) {
  const [step, go] = useState<"request" | "redeem" | "done">("request")
  const send = useWrite<void>("password_resets", "POST", () => go("redeem"))
  const reset = useWrite<void>("password_resets", "PATCH", () => {
    clearPrivate()
    go("done")
  })
  const request = step === "request"
  const pending = send.isPending || reset.isPending
  const error = request ? send.error : reset.error
  function switchStep() {
    send.reset()
    reset.reset()
    go(request ? "redeem" : "request")
  }
  function submit(e: SubmitEvent<HTMLFormElement>) {
    e.preventDefault()
    if (pending) return
    const form = new FormData(e.currentTarget)
    if (request) send.mutate({ email: String(form.get("email")).trim() })
    else reset.mutate({ token: String(form.get("token")).trim(), password: form.get("password") })
  }
  if (step === "done")
    return (
      <div className="stack">
        <h1>Password updated</h1>
        <p role="status">All sessions have ended. Sign in again with your new password.</p>
        <Button onClick={back}>Return to sign in</Button>
      </div>
    )
  return (
    <form className="stack" key={step} onSubmit={submit}>
      <h1>{request ? "Reset password" : "Set a new password"}</h1>
      {request ? (
        <>
          <p>Enter your account email. The reset token expires after 15 minutes.</p>
          <Field
            label="Email"
            name="email"
            type="email"
            required
            autoComplete="username"
            maxLength={254}
          />
        </>
      ) : (
        <>
          <p>
            {send.isSuccess ? "If the email matches an account, check your inbox. " : ""}Paste the
            token from your email within 15 minutes.
          </p>
          <Field
            label="Reset token"
            name="token"
            autoComplete="one-time-code"
            autoCapitalize="none"
            spellCheck={false}
            required
            type="password"
          />
          <Field
            label="New password"
            name="password"
            autoComplete="new-password"
            type="password"
            required
            minLength={12}
            hint="Use at least 12 characters."
            error={error?.field("password")}
          />
        </>
      )}
      {!request && error?.status === 400 && !error.field("password") ? (
        <Problem>This token is invalid, expired or already used. Request a new one.</Problem>
      ) : (
        <Failure error={error} />
      )}
      <Button disabled={pending} type="submit">
        {request ? "Send reset email" : "Save new password"}
      </Button>
      <Button disabled={pending} className="soft" onClick={switchStep}>
        {request ? "I already have a token" : "Request another token"}
      </Button>
      <Button disabled={pending} className="plain" onClick={back}>
        Back to sign in
      </Button>
    </form>
  )
}
