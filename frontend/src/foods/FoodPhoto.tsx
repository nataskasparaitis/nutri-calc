import { useState } from "react"
import { Carrot } from "lucide-react"
import { externalImage } from "../api/external"
import "./photo.css"

type PhotoProps = {
  source?: string | null
  size: "diary" | "picker" | "catalog" | "hero" | "medium"
}

export function FoodPhoto({ source, size }: PhotoProps) {
  const url = externalImage(source)
  const [failed, setFailed] = useState<string>()
  // A late download failure must not move the label or action under a finger.
  return (
    <span className={"food-photo photo-" + size + (url ? "" : " no-photo")} aria-hidden="true">
      {url && failed !== url ? (
        <img
          key={url}
          src={url}
          alt=""
          loading={size === "hero" || size === "medium" ? "eager" : "lazy"}
          decoding="async"
          referrerPolicy="no-referrer"
          onError={() => setFailed(url)}
        />
      ) : (
        <Carrot strokeWidth={1.6} />
      )}
    </span>
  )
}
