import process from "node:process"
import { spawnSync } from "node:child_process"
const result = spawnSync(process.execPath, ["node_modules/@playwright/test/cli.js", "test"], {
  stdio: "inherit",
  env: { ...process.env, PERF_LAB: "1" },
})
process.exitCode = result.status ?? 1
