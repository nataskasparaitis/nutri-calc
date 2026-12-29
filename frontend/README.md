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

The API uses signed HttpOnly SameSite=Lax cookies, Secure in production. Following [OWASP's custom header guidance](https://cheatsheetseries.owasp.org/cheatsheets/Cross-Site_Request_Forgery_Prevention_Cheat_Sheet.html), browser writes require the web client header and an exact Origin match. Reject cross-site Fetch Metadata. Keep CORS off. CLI clients can omit both browser-controlled headers. Never relax the origin check to accommodate a proxy. Same-origin API writes explicitly use the strict-origin referrer policy. This keeps the Origin header intact in WebKit without sending the page path or query. Other requests keep the no-referrer policy.

Kamal terminates HTTPS. Keep Rails private behind it, pin APP_HOST, forward the external scheme and host, and replace untrusted forwarding headers. Keep /up available to the health probe. Follow [the release checklist](RELEASE.md) to verify TLS, HSTS, host rejection, cookie flags and cache behavior on the live origin before release. Suppress request URLs, parameters and cookies in proxy and application logs. No third-party analytics, local credentials, persistent query cache or raw HTML rendering. Only load HTTPS product images with no referrer. Use noopener noreferrer for future external links. Treat any cross-account access or unauthorized browser mutation as a release blocker.

## Browser verification

Use a local MySQL account with access to nutri_calc_browser_test. In the repository root set RAILS_ENV=test, BROWSER_TEST=1, DB_HOST=127.0.0.1 and the local DB_USERNAME, DB_PASSWORD and DB_PORT. Leave BRUNO_TEST and DATABASE_URL unset. Run `ruby bin/rails db:prepare db:seed`. From frontend run `npx playwright install chromium webkit`, `npm run build` then `npm run browser`. Playwright owns the loopback Rails and preview processes on ports 3101 and 4174. Do not start them separately.

The runner recreates its own synthetic accounts in the browser test database, including recipes with photo collages and a 125-entry day. It refuses to run on development or Bruno data. Mail uses the test adapter and tests intercept external requests. Credentials are generated per run. CI reports the failing test, assertion and step without uploading traces, cookies, videos or database dumps. The desktop and phone projects run in Chromium. The mobile-webkit project tests authentication, catalog permissions, recipe photo changes diary photos and the Rails-served release build with an emulated iPhone in WebKit. All three use the Europe/Vilnius time zone. Hardware, software keyboards and assistive technologies still need device checks. The desktop and phone suites also cover recipe creation, progress, account recovery, barcode scanning with a test camera, shopping lists, multi-store pricing and import review.

## Trying the website

For a personal desktop trial start Rails on loopback, run `npm run build` then `npm run preview -- --host 127.0.0.1` from frontend. Open http://127.0.0.1:4173. The test accounts above exist only while running browser checks. Use Create an account on your own local server.

Choose **Browse foods without an account** on the welcome screen or visit `/foods`. Guests can search the catalog, browse categories and read labels on `/foods/:id`. Sign in from a food to stay on that page. Signed-in users can save the food with the heart, or choose **Log food**, adjust the portion and choose **Save to diary**. Administrators also have **Manage**.

Search within **Favorites**, **Recent** or **Frequent** on the gallery or inside a picker. Try `/foods?view=favorites&search=varske`. In the diary and recipe ingredients, open a row to inspect the product. Use the pencil to change the recorded amount or the bin to remove it. Hover or move keyboard focus to reveal both actions. Touch devices show them directly.

The **Recipes** tab lists your saved recipes. Search by name or description in **My collection**, **Favorites** or **Popular recipes**. Results update as you type. Press Enter to search immediately or Escape to clear the words while keeping other filters. Use **Apply limits** to save nutrient ranges for the search. Create or open a recipe to manage ingredients, photos and visibility. Clear the address and save to return to ingredient photos.

For a short phone trial on trusted private Wi-Fi, bind the compiled preview only to your computer's private Wi-Fi address. In PowerShell, check the Wi-Fi IPv4 address with `Get-NetIPConfiguration` and substitute that address in `npm.cmd run preview -- --host YOUR_WIFI_IPV4 --port 4175 --bypass-lock`. Open the printed Network URL on the phone. Keep Rails on 127.0.0.1. The proxy also exposes the local API to devices on that network. Use a disposable login and sample data over HTTP. Stop the preview with Ctrl+C. Keep real credentials and personal entries on loopback or use a properly configured [HTTPS deployment](https://cheatsheetseries.owasp.org/cheatsheets/Transport_Layer_Security_Cheat_Sheet.html).

See [design notes](DESIGN.md), [accessibility results](ACCESSIBILITY.md) and [performance measurements](PERFORMANCE.md).
