import { readFileSync } from "node:fs"
import { gzipSync } from "node:zlib"
import process from "node:process"

export function initialFiles(manifest, entry = "index.html") {
  const seen = new Set()
  function visit(id) {
    if (seen.has(id)) return
    if (!manifest[id]) throw new Error("Missing bundle " + id)
    seen.add(id)
    for (const dep of manifest[id].imports ?? []) visit(dep)
  }
  visit(entry)
  return Array.from(seen, (id) => manifest[id].file)
}
export function enforce(bytes, limit = 200 * 1024) {
  if (bytes > limit) throw new Error("Initial diary JavaScript exceeds the 200 KiB gzip budget")
}
if (import.meta.main) {
  const manifest = JSON.parse(readFileSync("dist/.vite/manifest.json", "utf8"))
  const files = initialFiles(manifest)
  const bytes = files.reduce((sum, file) => sum + gzipSync(readFileSync("dist/" + file)).length, 0)
  process.stdout.write(
    "Initial diary JavaScript " + (bytes / 1024).toFixed(2) + " KiB gzip / 200 KiB\n",
  )
  enforce(bytes)
}
