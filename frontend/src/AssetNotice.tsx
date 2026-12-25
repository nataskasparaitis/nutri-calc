import { useEffect, useState } from "react"
import { Button } from "./ui/controls"

export function AssetNotice() {
  const [failed, show] = useState(false)
  useEffect(() => {
    const notify = () => show(true)
    window.addEventListener("vite:preloadError", notify)
    return () => window.removeEventListener("vite:preloadError", notify)
  }, [])
  if (!failed) return null
  return (
    <aside role="alert" className="card row wrap spread asset-notice">
      <span>
        Part of the site couldn’t load. Save any changes, then reload for the latest version.
      </span>
      <Button onClick={() => window.location.reload()}>Reload site</Button>
    </aside>
  )
}
