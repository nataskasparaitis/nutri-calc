import { afterEach, it, expect, vi } from "vitest"
import { api, cache, clearPrivate, downloadFile, expired } from "./client"
afterEach(clearPrivate)
function reply(status: number, body: string | null = null) {
  const fetch = vi.fn().mockResolvedValue(new Response(body, { status }))
  vi.stubGlobal("fetch", fetch)
  return fetch
}
it.each(["POST", "PATCH", "DELETE"] as const)(
  "preserves the origin for %s writes",
  async (method) => {
    const fetch = reply(204)
    await api("session", { method })
    expect(fetch).toHaveBeenCalledWith(
      "/api/v1/session",
      expect.objectContaining({
        method,
        referrerPolicy: "strict-origin",
        mode: "same-origin",
        credentials: "same-origin",
        headers: expect.objectContaining({ "X-Nutri-Client": "web" }),
      }),
    )
  },
)
it.each([202, 204])("handles empty %s", async (status) => {
  reply(status)
  expect(await api("session", { method: "DELETE" })).toBeUndefined()
})
it("downloads without parsing", async () => {
  reply(200, "file")
  expect((await downloadFile("files")).size).toBe(4)
})
it.each([400, 401, 403, 404, 429, 500])("keeps status %s on bad responses", async (status) => {
  reply(status, "html")
  await expect(api("session")).rejects.toMatchObject({ status })
})
it("expires only private requests and passes field errors", async () => {
  const onExpiry = vi.fn()
  window.addEventListener(expired, onExpiry, { once: true })
  reply(401)
  await expect(api("users/1")).rejects.toThrow()
  expect(onExpiry).toHaveBeenCalledOnce()
  reply(400, JSON.stringify({ errors: { name: ["taken"] } }))
  await expect(api("items")).rejects.toMatchObject({ fields: { name: ["taken"] } })
})
it("marks malformed saves uncertain and never replays", async () => {
  const fetch = reply(200, "<html>")
  await expect(api("items", { method: "POST" })).rejects.toMatchObject({ uncertain: true })
  expect(fetch).toHaveBeenCalledOnce()
})
it("times out without retrying a save", async () => {
  vi.stubGlobal(
    "fetch",
    vi.fn(
      (_, { signal }) =>
        new Promise((_, reject) => signal.addEventListener("abort", () => reject(signal.reason))),
    ),
  )
  await expect(api("items", { method: "POST", timeout: 10 })).rejects.toMatchObject({
    uncertain: true,
    message: "The request timed out.",
  })
})
it("deduplicates and discards late results after a user switch", async () => {
  let finish!: (s: string) => void
  const queryFn = vi.fn(
    () =>
      new Promise<string>((resolve) => {
        finish = resolve
      }),
  )
  const read = () => cache.fetchQuery({ queryKey: [1, "items?page=1"], queryFn }).catch(() => null)
  const a = read(),
    b = read()
  clearPrivate()
  cache.setQueryData([2, "items?page=1"], "new")
  finish("old")
  await Promise.all([a, b])
  expect(queryFn).toHaveBeenCalledOnce()
  expect(cache.getQueryData([1, "items?page=1"])).toBeUndefined()
  expect(cache.getQueryData([2, "items?page=1"])).toEqual("new")
})
