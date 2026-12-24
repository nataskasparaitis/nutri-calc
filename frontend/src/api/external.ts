export function externalImage(source?: string | null) {
  if (!source) return
  try {
    const url = new URL(source)
    if (url.protocol === "https:" && !url.password && !url.username) return url.href
  } catch {
    return
  }
}
