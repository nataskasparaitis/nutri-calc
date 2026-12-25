import {
  useLayoutEffect,
  useEffect,
  useId,
  useRef,
  type ComponentProps,
  type ReactNode,
} from "react"
import { X, type LucideIcon } from "lucide-react"
import { useBlocker } from "react-router-dom"

export function Button({
  className = "",
  type = "button",
  icon: Icon,
  children,
  ...props
}: ComponentProps<"button"> & { icon?: LucideIcon }) {
  return (
    <button type={type} className={"btn " + className} {...props}>
      {Icon && <Icon aria-hidden="true" size={18} />}
      {children}
    </button>
  )
}
export function Field({
  label,
  hint,
  error,
  ...props
}: ComponentProps<"input"> & { label: string; hint?: string; error?: string }) {
  const id = useId()
  return (
    <div className="field">
      <label htmlFor={id}>{label}</label>
      <input
        {...props}
        id={id}
        aria-invalid={!!error}
        aria-describedby={error || hint ? id + "-hint" : undefined}
      />
      {(error || hint) && (
        <small id={id + "-hint"} className={error ? "error" : ""}>
          {error || hint}
        </small>
      )}
    </div>
  )
}
export function Loading({ children = "Loading…" }: { children?: ReactNode }) {
  return (
    <p role="status" className="muted">
      {children}
    </p>
  )
}
export function Problem({ children, retry }: { children: ReactNode; retry?: () => void }) {
  return (
    <div className="error request-problem">
      <p role="alert">{children}</p>
      {retry && (
        <Button className="soft" onClick={retry}>
          Try again
        </Button>
      )}
    </div>
  )
}
export function Empty({ title, children }: { title: string; children?: ReactNode }) {
  return (
    <div className="empty">
      <h2>{title}</h2>
      {children}
    </div>
  )
}
export function Dialog({
  title,
  children,
  close,
}: {
  title: string
  children: ReactNode
  close: () => void
}) {
  const ref = useRef<HTMLDialogElement>(null)
  const id = useId()
  useLayoutEffect(() => {
    const dialog = ref.current!
    dialog.showModal()
    return () => dialog.close()
  }, [])
  return (
    <dialog
      aria-labelledby={id}
      ref={ref}
      onCancel={(e) => {
        e.preventDefault()
        close()
      }}
    >
      <div className="row spread">
        <h2 id={id}>{title}</h2>
        <Button className="plain" aria-label="Close" onClick={close}>
          <X />
        </Button>
      </div>
      {children}
    </dialog>
  )
}
export function Confirm({
  title,
  action,
  children,
  cancel,
  confirm,
  busy = false,
}: {
  title: string
  action: string
  children: ReactNode
  cancel: () => void
  confirm: () => void
  busy?: boolean
}) {
  return (
    <Dialog
      title={title}
      close={() => {
        if (!busy) cancel()
      }}
    >
      {children}
      <div className="row wrap">
        <Button className="soft" disabled={busy} onClick={cancel}>
          Cancel
        </Button>
        <Button className="danger" disabled={busy} onClick={confirm}>
          {action}
        </Button>
      </div>
    </Dialog>
  )
}
export function Unsaved({ dirty, bypass }: { dirty: boolean; bypass?: { current: boolean } }) {
  const blocker = useBlocker(() => dirty && !bypass?.current)
  useEffect(() => {
    if (!dirty) return
    function warn(event: BeforeUnloadEvent) {
      event.preventDefault()
      event.returnValue = true
    }
    window.addEventListener("beforeunload", warn)
    return () => window.removeEventListener("beforeunload", warn)
  }, [dirty])
  if (blocker.state !== "blocked") return null
  return (
    <Confirm
      title="Discard changes?"
      action="Discard"
      cancel={blocker.reset}
      confirm={blocker.proceed}
    >
      <p>Your edits have not been saved.</p>
    </Confirm>
  )
}
