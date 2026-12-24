import { useState } from "react"
import { ChefHat } from "lucide-react"
import { externalImage } from "../api/external"
import "./photos.css"

export type RecipeImages = {
  image_url?: string | null
  ingredient_image_urls?: string[]
}

export function RecipePhoto({ recipe, small = false }: { recipe: RecipeImages; small?: boolean }) {
  const [failed, setFailed] = useState<string[]>([])
  const custom = externalImage(recipe.image_url)
  const useCover = custom && !failed.includes(custom)
  const urls = useCover
    ? [custom]
    : [...new Set((recipe.ingredient_image_urls ?? []).map(externalImage))]
        .filter((url): url is string => !!url && !failed.includes(url))
        .slice(0, 4)
  return (
    <span
      className={
        "recipe-photo" + (small ? " recipe-thumbnail" : "") + (useCover ? " recipe-cover" : "")
      }
      data-images={urls.length}
      aria-hidden="true"
    >
      {urls.length === 0 && <ChefHat strokeWidth={1.6} />}
      {urls.map((url) => (
        <img
          key={url}
          alt=""
          src={url}
          loading="lazy"
          decoding="async"
          referrerPolicy="no-referrer"
          onError={() => setFailed((previous) => [...previous, url])}
        />
      ))}
    </span>
  )
}
