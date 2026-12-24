import test from "node:test"
import assert from "node:assert/strict"
import { enforce, initialFiles } from "./budget.mjs"
test("counts shared chunks once, excluding lazy screens", () => {
  const files = initialFiles({
    "index.html": { file: "entry.js", imports: ["a", "b"], dynamicImports: ["later"] },
    a: { file: "a.js", imports: ["b"] },
    b: { file: "b.js" },
  })
  assert.deepEqual(files, ["entry.js", "a.js", "b.js"])
})
test("fails even one byte over the initial budget", () => {
  enforce(200 * 1024)
  assert.throws(() => enforce(200 * 1024 + 1), /exceeds/)
})
