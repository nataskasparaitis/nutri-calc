# NutriCalc website

Use Node 24 and its bundled npm in this directory. Run `npm ci` on Windows or Linux with the checked-in lockfile. In PowerShell, use `npm.cmd` if scripts are restricted.

Start Rails on 127.0.0.1 port 3000 using the repository instructions. Run `npm run dev` and open http://localhost:5173. Vite proxies relative /api requests to Rails. Keep secrets in Rails. Anything included in the website can be read by a visitor. Vite environment-file loading is disabled.

- `npm test` runs component tests.
- `npm run format` formats tracked source types.
- `npm run check` checks formatting, strict TypeScript, lint, tests and production compilation in order. Any failure stops CI.
- `npm run build` creates dist. Use `npm run preview` to inspect it locally.
- `npx playwright install chromium` then `npm run browser` runs desktop and mobile smoke tests against a separate local server with intercepted API calls. Only use generated test data.

Keep state near its owner. Split UI by responsibility, derive values during render and reserve effects for external systems. See [Thinking in React](https://react.dev/learn/thinking-in-react) and [You might not need an effect](https://react.dev/learn/you-might-not-need-an-effect). Exercise behavior through [accessible controls](https://testing-library.com/docs/guiding-principles/) in tests.
