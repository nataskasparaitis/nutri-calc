import { QueryClient, useQuery, useMutation } from "@tanstack/react-query"
type Method = "GET" | "PUT" | "PATCH" | "POST" | "DELETE"
type Options = {
  method?: Method
  body?: object
  signal?: AbortSignal
  timeout?: number
  download?: boolean
  idempotencyKey?: string
}
type Details = Record<string, string[] | string>

const messages: Record<number, string> = {
  400: "Check the highlighted details.",
  401: "Sign in again to continue.",
  403: "You do not have permission for this action.",
  404: "This record is no longer available.",
  429: "Too many attempts. Please wait a few minutes before trying again.",
}
export class ApiError extends Error {
  constructor(
    readonly status: number,
    readonly fields: Details = {},
    readonly uncertain = false,
    reason?: string,
  ) {
    super(
      reason ??
        messages[status] ??
        "Unable to reach the service. Check your connection and try again.",
    )
  }
  field(name: string) {
    const error = this.fields[name]
    return Array.isArray(error) ? error.join(", ") : error
  }
}
export const cache = new QueryClient({
  defaultOptions: {
    queries: { retry: false, staleTime: 15000, networkMode: "always" },
    mutations: { retry: false, networkMode: "always", gcTime: 0 },
  },
})
export function clearPrivate() {
  cache.clear()
}
export const expired = "nutricalc:expired"

export async function api<T>(
  path: string,
  { method = "GET", body, signal, timeout = 14000, download, idempotencyKey }: Options = {},
): Promise<T> {
  const timer = AbortSignal.timeout(timeout)
  const write = method !== "GET"
  try {
    const response = await fetch("/api/v1/" + path, {
      method,
      signal: signal ? AbortSignal.any([signal, timer]) : timer,
      credentials: "same-origin",
      mode: "same-origin",
      // WebKit can send Origin: null on writes under the page's no-referrer policy.
      // Send only the origin to our API, never a diary path or query string.
      referrerPolicy: write ? "strict-origin" : "no-referrer",
      cache: "no-store",
      redirect: "error",
      headers: {
        Accept: download ? "application/octet-stream" : "application/json",
        "X-Nutri-Client": "web",
        ...(idempotencyKey && { "Idempotency-Key": idempotencyKey }),
        ...(body && { "Content-Type": "application/json" }),
      },
      body: body && JSON.stringify(body),
    })
    if (!response.ok) {
      const fields = (await response.json().catch(() => null))?.errors
      if (response.status === 401 && path !== "session") window.dispatchEvent(new Event(expired))
      throw new ApiError(response.status, fields, write && response.status >= 500)
    }
    if (download) {
      const blob = await response.blob()
      const filename = response.headers
        .get("Content-Disposition")
        ?.match(/filename="?([A-Za-z0-9_-]+\.json)"?(?:;|$)/i)?.[1]
      return (filename ? new File([blob], filename, { type: blob.type }) : blob) as T
    }
    if (response.status === 204) return undefined as T
    const text = await response.text()
    if (!text && response.status === 202) return undefined as T
    const json = JSON.parse(text)
    if (!json || typeof json !== "object" || Array.isArray(json)) throw new SyntaxError()
    return json
  } catch (error) {
    if (error instanceof ApiError || signal?.aborted) throw error
    throw new ApiError(
      0,
      {},
      write,
      timer.aborted
        ? "The request timed out."
        : error instanceof SyntaxError
          ? "The server sent an unreadable response."
          : undefined,
    )
  }
}
export const downloadFile = (path: string, signal?: AbortSignal) =>
  api<Blob>(path, { download: true, signal })
export type Page = {
  current_page: number
  total_pages: number
  total_entries: number
  per_page: number
}
export function useRead<T>(
  account: number,
  path: string,
  enabled = true,
  staleTime = 15000,
  refetchInterval: number | false = false,
  revision?: string,
) {
  return useQuery<T, ApiError>({
    queryKey: revision ? [account, path, revision] : [account, path],
    // Preserve open editors across a revision change, never across pages or accounts.
    placeholderData: revision
      ? (previous, query) =>
          query?.queryKey[0] === account && query.queryKey[1] === path ? previous : undefined
      : undefined,
    enabled,
    staleTime,
    refetchInterval,
    queryFn: ({ signal }) => api<T>(path, { signal }),
  })
}
export function useWrite<T>(
  path: string,
  method: Exclude<Method, "GET">,
  done: (result: T) => void,
) {
  return useMutation<T, ApiError, object | undefined>({
    mutationFn: (body) => api<T>(path, { method, body }),
    onSuccess: done,
  })
}
