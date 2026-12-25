import { ApiError } from "./client"
import { Problem } from "../ui/controls"
export function Failure({ error, retry }: { error: ApiError | null; retry?: () => void }) {
  if (!error) return null
  return (
    <Problem retry={error.uncertain ? undefined : retry}>
      {error.uncertain
        ? "The change may have been saved. Check the latest records before submitting again."
        : error.message}
      {Object.keys(error.fields).map((name) => (
        <span key={name}>
          <br />
          {name === "base" ? "" : name.replaceAll("_", " ") + " "}
          {error.field(name)}
        </span>
      ))}
    </Problem>
  )
}
