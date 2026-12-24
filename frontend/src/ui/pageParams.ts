export function pageNumber(params: URLSearchParams) {
  const raw = params.get("page") ?? ""
  return /^[1-9]\d*$/.test(raw) && Number.isSafeInteger(Number(raw)) ? Number(raw) : 1
}

export function withPage(current: URLSearchParams, page: number) {
  const params = new URLSearchParams(current)
  if (page > 1) params.set("page", String(page))
  else params.delete("page")
  return params
}
