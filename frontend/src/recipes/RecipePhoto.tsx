import { useState } from "react"
import { ChefHat } from "lucide-react"
import { externalImage } from "../api/external"
import "./photos.css"

export type RecipeImages = {
  image_url?: string | null
  ingredient_image_urls?: string[]
}

type Props = {
  recipe: RecipeImages
  size?: "gallery" | "hero" | "medium" | "diary"
}

export function RecipePhoto({ recipe, size = "gallery" }: Props) {
  const [failed, setFailed] = useState<string[]>([])
  const custom = externalImage(recipe.image_url)
  const ingredients = [...new Set((recipe.ingredient_image_urls ?? []).map(externalImage))].filter(
    (url): url is string => !!url,
  )
  const useCover = custom && !failed.includes(custom)
  const urls = useCover ? [custom] : ingredients.filter((url) => !failed.includes(url)).slice(0, 4)
  // Preserve the frame if a slow cover or collage fails after the page is usable.
  const empty = !custom && !ingredients.length
  return (
    <span
      className={"recipe-photo" + (useCover ? " recipe-cover" : "") + (empty ? " no-photo" : "")}
      data-size={size}
      data-images={urls.length}
      aria-hidden="true"
    >
      {urls.length === 0 && <ChefHat strokeWidth={1.6} />}
      {urls.map((url) => (
        <img
          key={url}
          alt=""
          src={url}
          loading={size === "hero" || size === "medium" ? "eager" : "lazy"}
          decoding="async"
          referrerPolicy="no-referrer"
          onError={() => setFailed((previous) => [...previous, url])}
        />
      ))}
    </span>
  )
}
