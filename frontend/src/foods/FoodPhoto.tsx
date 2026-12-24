import { useState } from "react"
import { Carrot, ChefHat } from "lucide-react"
import { externalImage } from "../api/external"
import "./photo.css"

type PhotoProps = {
  source?: string | null
  size: "diary" | "picker" | "catalog" | "detail"
  recipe?: boolean
}

export function FoodPhoto({ source, size, recipe }: PhotoProps) {
  const url = externalImage(source)
  const [failed, setFailed] = useState<string>()
  const Icon = recipe ? ChefHat : Carrot
  return (
    <span className={"food-photo photo-" + size} aria-hidden="true">
      {url && failed !== url ? (
        <img
          key={url}
          src={url}
          alt=""
          loading={size === "detail" ? "eager" : "lazy"}
          decoding="async"
          referrerPolicy="no-referrer"
          onError={() => setFailed(url)}
        />
      ) : (
        <Icon strokeWidth={1.6} />
      )}
    </span>
  )
}
