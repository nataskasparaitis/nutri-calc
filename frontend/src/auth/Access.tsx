import { Link } from "react-router-dom"
import { Carrot } from "lucide-react"
import { Recovery } from "./Recovery"
import { useState, type SubmitEvent } from "react"
import { Eye, EyeOff, ArrowRight } from "lucide-react"
import { useWrite } from "../api/client"
import { Failure } from "../api/Failure"
import { Button, Field, Problem } from "../ui/controls"
import { Brand } from "../ui/Shell"
import type { User } from "./session"
import bowl from "./bowl.svg"
import "./access.css"

export function Access({
  onLogin,
  refresh,
}: {
  onLogin: (user: User) => void
  refresh: () => void
}) {
  const [recover, setRecover] = useState(false)
  const [register, setRegister] = useState(false)
  return (
    <main className="access">
      <section className="art" aria-label="Food diary">
        <img src={bowl} width="540" height="475" alt="" />
        <h2>Nutrition, day by day.</h2>
        <p>Log your meals and keep track of your daily nutrition in one place.</p>
      </section>
      <div className="welcome">
        <Brand />
        {recover ? (
          <Recovery back={() => setRecover(false)} />
        ) : (
          <LoginForm
            key={String(register)}
            register={register}
            toggle={() => setRegister(!register)}
            onLogin={onLogin}
            refresh={refresh}
            recover={() => setRecover(true)}
          />
        )}
        {!recover && (
          <Link className="btn plain" to="/foods">
            <Carrot size={19} aria-hidden="true" /> Browse foods without an account
          </Link>
        )}
      </div>
    </main>
  )
}

function LoginForm({
  refresh,
  recover,
  register,
  toggle,
  onLogin,
}: {
  refresh: () => void
  recover: () => void
  register: boolean
  toggle: () => void
  onLogin: (user: User) => void
}) {
  const [show, setShow] = useState(false)
  const { mutate, isPending, error } = useWrite<{ user: User }>(
    register ? "users" : "session",
    "POST",
    (result) => onLogin(result.user),
  )
  function submit(e: SubmitEvent<HTMLFormElement>) {
    e.preventDefault()
    if (!isPending && !error?.uncertain) mutate(Object.fromEntries(new FormData(e.currentTarget)))
  }
  return (
    <form onSubmit={submit} className="stack">
      <div>
        <h1>{register ? "Create an account" : "Welcome back"}</h1>
        <p className="muted">
          {register ? "Start your personal food diary." : "Sign in to your food diary."}
        </p>
      </div>
      {register && (
        <Field
          name="nickname"
          label="Nickname"
          autoComplete="nickname"
          required
          minLength={3}
          maxLength={20}
          pattern="[a-zA-Z0-9_.\-]{3,20}"
          hint="3–20 letters (A–Z), digits, dots, dashes or underscores."
          error={error?.field("nickname")}
        />
      )}
      <Field
        name="email"
        label="Email"
        type="email"
        autoComplete="username"
        placeholder="you@example.com"
        required
        maxLength={254}
        error={error?.field("email")}
      />
      <div className="password">
        <Field
          name="password"
          label="Password"
          type={show ? "text" : "password"}
          autoComplete={register ? "new-password" : "current-password"}
          required
          minLength={register ? 12 : undefined}
          hint={register ? "Use at least 12 characters." : undefined}
          placeholder={register ? "Create a password" : "Enter your password"}
          error={error?.field("password")}
        />
        <Button
          className="plain"
          aria-label={show ? "Hide password" : "Show password"}
          onClick={() => setShow(!show)}
        >
          {show ? <EyeOff size={20} /> : <Eye size={20} />}
        </Button>
      </div>
      {!register && (
        <Button className="plain password-help" disabled={isPending} onClick={recover}>
          Forgot password?
        </Button>
      )}
      {error?.status === 401 ? (
        <Problem>Incorrect email or password.</Problem>
      ) : error?.status === 403 ? (
        <Problem>
          The site could not verify this browser request. Reload the page and try again.
        </Problem>
      ) : (
        <Failure error={error} />
      )}
      {error?.uncertain ? (
        <Button onClick={refresh}>Check sign-in status</Button>
      ) : (
        <Button type="submit" disabled={isPending}>
          {isPending ? "Please wait…" : register ? "Create account" : "Sign in"}{" "}
          <ArrowRight size={19} />
        </Button>
      )}
      <div className="switch muted">
        {register ? "Already registered?" : "New to NutriCalc?"}{" "}
        <Button disabled={isPending} className="plain" onClick={toggle}>
          {register ? "Sign in" : "Create an account"}
        </Button>
      </div>
    </form>
  )
}
