import { createContext, useContext, useEffect, useState } from "react"
import { api, ApiError, clearPrivate, expired } from "../api/client"
import type { StoredChoices } from "../prices/market"
export type User = {
  id: number
  email: string
  nickname: string
  admin: boolean
  store_preferences?: StoredChoices
}
export const Account = createContext<User | null>(null)
export function useAccount() {
  const user = useContext(Account)
  if (!user) throw new Error("Missing session")
  return user
}
type State = User | null | "loading" | "failed"
let channel: BroadcastChannel | undefined
export function useSession() {
  const [user, setUser] = useState<State>("loading")
  const [version, setVersion] = useState(0)
  function refresh() {
    clearPrivate()
    setUser("loading")
    setVersion((i) => i + 1)
  }
  function change(next: User | null) {
    clearPrivate()
    setUser(next)
    channel?.postMessage("refresh")
  }
  useEffect(() => {
    const controller = new AbortController()
    function lost() {
      change(null)
    }
    function restore(event: PageTransitionEvent) {
      if (event.persisted) refresh()
    }
    if ("BroadcastChannel" in window) {
      channel = new BroadcastChannel("nutri-session")
      channel.onmessage = refresh
    }
    window.addEventListener(expired, lost)
    window.addEventListener("pageshow", restore)
    api<{ user: User }>("session", { signal: controller.signal }).then(
      (data) => {
        if (!controller.signal.aborted) setUser(data.user)
      },
      (err) => {
        if (!controller.signal.aborted)
          setUser(err instanceof ApiError && err.status === 401 ? null : "failed")
      },
    )
    return () => {
      controller.abort()
      channel?.close()
      channel = undefined
      window.removeEventListener(expired, lost)
      window.removeEventListener("pageshow", restore)
    }
  }, [version])
  return { user, change, refresh }
}
