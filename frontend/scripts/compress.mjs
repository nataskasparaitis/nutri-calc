import { readFileSync, readdirSync, writeFileSync } from "node:fs"
import { gzipSync } from "node:zlib"
import { join } from "node:path"
const base = "dist/assets"
for (const name of readdirSync(base)) {
  if (!/\.(css|js|svg)$/.test(name)) continue
  const path = join(base, name)
  writeFileSync(path + ".gz", gzipSync(readFileSync(path), { level: 9 }))
}
