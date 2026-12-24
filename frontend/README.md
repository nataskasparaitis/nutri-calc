# NutriCalc website

Use Node 24 and its bundled npm in this directory. Run `npm ci` on Windows or Linux with the checked-in lockfile. In PowerShell, use `npm.cmd` if scripts are restricted.

Start Rails on 127.0.0.1 port 3000 using the repository instructions. Run `npm run dev` and open http://localhost:5173. Vite proxies relative /api requests to Rails. Keep secrets in Rails. Anything included in the website can be read by a visitor. Vite environment-file loading is disabled.

- `npm test` runs component tests.
- `npm run format` formats tracked source types.
- `npm run check` checks formatting, strict TypeScript, lint, tests and production compilation in order. Any failure stops CI.
- `npm run build` creates dist. Use `npm run preview` to inspect it locally.
- `npx playwright install chromium` then `npm run browser` runs desktop and mobile smoke tests against a separate local server with intercepted API calls. Only use generated test data.

Keep state near its owner. Split UI by responsibility, derive values during render and reserve effects for external systems. See [Thinking in React](https://react.dev/learn/thinking-in-react) and [You might not need an effect](https://react.dev/learn/you-might-not-need-an-effect). Exercise behavior through [accessible controls](https://testing-library.com/docs/guiding-principles/) in tests.

## Browser security

The API uses signed HttpOnly SameSite=Lax cookies, Secure in production. Following [OWASP's custom header guidance](https://cheatsheetseries.owasp.org/cheatsheets/Cross-Site_Request_Forgery_Prevention_Cheat_Sheet.html), browser writes require the web client header and an exact Origin match. Reject cross-site Fetch Metadata. Keep CORS off. CLI clients can omit both browser-controlled headers. Never relax the origin check to accommodate a proxy.

Kamal terminates HTTPS. Keep Rails private behind it, pin APP_HOST, forward the external scheme and host, and replace untrusted forwarding headers. Keep /up available to the health probe. The public deployment in #153 must reproduce the preview security headers and verify TLS, HSTS, host rejection, cookie flags and cache behavior on the live origin before release. Suppress request URLs, parameters and cookies in proxy and application logs. No third-party analytics, local credentials, persistent query cache or raw HTML rendering. Only load HTTPS product images with no referrer. Use noopener noreferrer for future external links. Treat any cross-account access or unauthorized browser mutation as a release blocker.
