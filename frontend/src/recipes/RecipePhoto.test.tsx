import { fireEvent, render } from "@testing-library/react"
import { expect, it } from "vitest"
import { RecipePhoto } from "./RecipePhoto"

const images = [1, 2, 3, 4, 5].map((i) => "https://example.com/" + i + ".png")
function sources(container: HTMLElement) {
  return Array.from(container.querySelectorAll("img"), (img) => img.src)
}

it("prefers the cover and recovers from missing, duplicate and failed images", () => {
  const cover = "https://example.com/dish.jpg"
  const { container } = render(
    <RecipePhoto
      recipe={{
        image_url: cover,
        ingredient_image_urls: ["", "http://example.org/a", images[0]!, ...images.slice(0, 4)],
      }}
    />,
  )
  expect(sources(container)).toEqual([cover])
  expect(container.querySelector("img")).toHaveAttribute("loading", "lazy")
  for (let n = 4; n >= 0; n--) {
    fireEvent.error(container.querySelector("img")!)
    expect(sources(container)).toEqual(images.slice(4 - n, 4))
    expect(container.firstElementChild).toHaveAttribute("data-images", String(n))
  }
  expect(container.querySelector("svg")).toBeInTheDocument()
  expect(container.firstElementChild).not.toHaveClass("no-photo")
})

it("shows at most four ingredient images and clears the collage when there are none", () => {
  const { container, rerender } = render(
    <RecipePhoto size="diary" recipe={{ ingredient_image_urls: images }} />,
  )
  expect(sources(container)).toEqual(images.slice(0, 4))
  expect(container.querySelector("img")).toHaveAttribute("loading", "lazy")
  rerender(<RecipePhoto size="diary" recipe={{ image_url: null }} />)
  expect(sources(container)).toEqual([])
  expect(container.firstElementChild).toHaveClass("no-photo")
})

it("loads detail and portion images immediately, including a fallback collage", () => {
  const recipe = { image_url: "https://example.com/meal.jpg", ingredient_image_urls: images }
  const { container, rerender } = render(<RecipePhoto recipe={recipe} size="hero" />)
  expect(container.querySelector("img")).toHaveAttribute("loading", "eager")
  fireEvent.error(container.querySelector("img")!)
  expect(container.querySelectorAll('img[loading="eager"]')).toHaveLength(4)
  rerender(<RecipePhoto recipe={recipe} size="medium" />)
  expect(container.querySelectorAll('img[loading="eager"]')).toHaveLength(4)
})
