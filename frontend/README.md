# NutriCalc website

Use Node 24 and its bundled npm in this directory. Run `npm ci` on Windows or Linux with the checked-in lockfile. In PowerShell, use `npm.cmd` if scripts are restricted.

Start Rails on 127.0.0.1 port 3000 using the repository instructions. Run `npm run dev` and open http://localhost:5173. Vite proxies relative /api requests to Rails. Keep secrets in Rails. Anything included in the website can be read by a visitor. Vite environment-file loading is disabled.

- `npm test` runs component tests.
- `npm run format` formats tracked source types.
- `npm run check` checks formatting, strict TypeScript, lint, tests and production compilation in order. Any failure stops CI.
- `npm run build` creates dist. Use `npm run preview` to inspect it locally.
- See the browser steps below for the production journeys.

Keep state near its owner. Split UI by responsibility, derive values during render and reserve effects for external systems. See [Thinking in React](https://react.dev/learn/thinking-in-react) and [You might not need an effect](https://react.dev/learn/you-might-not-need-an-effect). Exercise behavior through [accessible controls](https://testing-library.com/docs/guiding-principles/) in tests.

## Browser security

The API uses signed HttpOnly SameSite=Lax cookies, Secure in production. Following [OWASP's custom header guidance](https://cheatsheetseries.owasp.org/cheatsheets/Cross-Site_Request_Forgery_Prevention_Cheat_Sheet.html), browser writes require the web client header and an exact Origin match. Reject cross-site Fetch Metadata. Keep CORS off. CLI clients can omit both browser-controlled headers. Never relax the origin check to accommodate a proxy.

Kamal terminates HTTPS. Keep Rails private behind it, pin APP_HOST, forward the external scheme and host, and replace untrusted forwarding headers. Keep /up available to the health probe. The public deployment in #153 must reproduce the preview security headers and verify TLS, HSTS, host rejection, cookie flags and cache behavior on the live origin before release. Suppress request URLs, parameters and cookies in proxy and application logs. No third-party analytics, local credentials, persistent query cache or raw HTML rendering. Only load HTTPS product images with no referrer. Use noopener noreferrer for future external links. Treat any cross-account access or unauthorized browser mutation as a release blocker.

## Browser verification

Use a local MySQL account with access to nutri_calc_browser_test. In the repository root set RAILS_ENV=test, BROWSER_TEST=1, DB_HOST=127.0.0.1 and the local DB_USERNAME, DB_PASSWORD and DB_PORT. Leave BRUNO_TEST and DATABASE_URL unset. Run `ruby bin/rails db:prepare db:seed`. From frontend run `npx playwright install chromium`, `npm run build` then `npm run browser`. Playwright owns the loopback Rails and preview processes on ports 3101 and 4174. Do not start them separately.

The runner recreates its own synthetic accounts in the browser test database, including a 125-entry day. It refuses to run on development or Bruno data. Mail uses the test adapter and tests intercept external requests. Credentials are generated per run. CI reports the failing test, assertion and step without uploading traces, cookies, videos or database dumps. Use the viewport projects desktop and phone with Chromium and the Europe/Vilnius time zone. Hardware, software keyboards and assistive technologies still need device checks. Extend these journeys when recipes, goals, camera, account recovery and other screens become available.
