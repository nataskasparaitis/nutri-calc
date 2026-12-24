import { useState } from "react"
import { Carrot } from "lucide-react"
import { externalImage } from "../api/external"
import "./photo.css"

type PhotoProps = {
  source?: string | null
  size: "diary" | "picker" | "catalog"
}

export function FoodPhoto({ source, size }: PhotoProps) {
  const url = externalImage(source)
  const [failed, setFailed] = useState<string>()
  return (
    <span className={"food-photo photo-" + size} aria-hidden="true">
      {url && failed !== url ? (
        <img
          key={url}
          src={url}
          alt=""
          loading="lazy"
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
