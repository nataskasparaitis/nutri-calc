import { useEffect, useState, type ReactNode } from "react"
import { X } from "lucide-react"
import { Button } from "../ui/controls"

type Props = { children: ReactNode; dismiss: () => void; autoHide: boolean; busy: boolean }
export function MoveNotice({ children, dismiss, autoHide, busy }: Props) {
  const [hovered, setHovered] = useState(false)
  const [focused, setFocused] = useState(false)
  useEffect(() => {
    if (!autoHide || hovered || focused) return
    const timeout = window.setTimeout(dismiss, 5000)
    return () => window.clearTimeout(timeout)
  }, [autoHide, dismiss, focused, hovered])
  return (
    <div
      className="move-notice row"
      role="status"
      onPointerMove={(event) => {
        // A notice can appear beneath a stationary pointer, including WebKit's emulated mouse.
        if (
          autoHide &&
          event.pointerType === "mouse" &&
          window.matchMedia("(any-hover: hover)").matches
        ) {
          setHovered(true)
        }
      }}
      onPointerLeave={() => setHovered(false)}
      onFocus={() => setFocused(true)}
      onBlur={(event) => {
        if (!event.currentTarget.contains(event.relatedTarget)) setFocused(false)
      }}
    >
      {children}
      {!busy && <Button className="plain" aria-label="Dismiss" icon={X} onClick={dismiss} />}
    </div>
  )
}
