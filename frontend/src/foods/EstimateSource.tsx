import type { Food } from "./food"

export function EstimateSource({ source }: { source: NonNullable<Food["nutrition_estimate"]> }) {
  return (
    <small>
      Estimated nutrition for the edible portion ·{" "}
      <a target="_blank" rel="noreferrer" href={source.url}>
        {source.name}
      </a>
      <br />
      <a target="_blank" rel="noreferrer" href="https://www.matvaretabellen.no">
        Matvaretabellen 2026
      </a>
      . Norwegian Food Safety Authority.{" "}
      <a target="_blank" rel="noreferrer" href="https://creativecommons.org/licenses/by/4.0/">
        CC BY 4.0
      </a>
    </small>
  )
}
