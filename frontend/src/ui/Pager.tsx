import type { Page } from "../api/client"
import { Button } from "./controls"
export function Pager({ page, select }: { page: Page; select: (page: number) => void }) {
  const { current_page: current, total_pages: total } = page
  if (total <= 1 && current === 1) return null
  return (
    <div role="group" aria-label="Pagination" className="row wrap spread">
      <Button
        className="soft"
        disabled={current <= 1}
        onClick={() => select(Math.max(1, Math.min(current - 1, total)))}
      >
        Previous
      </Button>
      <span aria-live="polite">
        {current <= total ? current + " of " + total : "Page unavailable"}
      </span>
      <Button className="soft" disabled={current >= total} onClick={() => select(current + 1)}>
        Next
      </Button>
    </div>
  )
}
