# Nutri Calc

A Rails JSON API for a food catalog, personal recipes, favorites and weighed food logs.
The [Bruno collection](bruno) is an interactive client and an end-to-end test suite.

## Run locally

Use Ruby 4.0.10, Bundler, MySQL 8.4 and the MySQL client development libraries.
On Windows use RubyInstaller with Devkit and the matching 64-bit MySQL client.
Configure `DB_HOST`, `DB_PORT`, `DB_USERNAME` and `DB_PASSWORD` in your shell.
Use a local database account with access to `nutri_calc_development` and `nutri_calc_test`.
Keep credentials outside Git. Tests can erase the test database.

```sh
bundle install
ruby bin/rails db:prepare
ruby bin/rails db:seed
ruby bin/rails server -b 127.0.0.1
```

Check [server health](http://127.0.0.1:3000/up). The root URL has no web interface.

## First use

1. Open `bruno` as a collection, choose **local**, and send **Register** with your own email, nickname and a unique password of at least 12 characters. For a permanent account reference private Bruno variables in the body. Never save a real password in a tracked file. Registration sets a signed session cookie.
2. To maintain the shared catalog, grant your local account access from a second shell using the same database settings. Replace the sample address with the registered email.
   ```sh
   ruby bin/rails users:make_admin EMAIL=you@example.com
   ```
   Revoke it with `ruby bin/rails users:remove_admin EMAIL=you@example.com`. API requests cannot grant roles. Only the original creator can edit or retire a catalog item.
3. For subsequent sessions use **Log in** with the same private variables. Use **Create item**, then **Create recipe** and **Create recipe item**, or **Log an item**. Bruno passes IDs between requests. To keep personal data, run individual requests. The automated test sequence includes deletions.

## API conventions

All paths below start with `/api/v1`. Send flat JSON bodies and keep the session cookie.
Public catalog reads are available without signing in. Personal resources require the authenticated user's ID in the path.

| Resource | Collection | Member at /:id |
| --- | --- | --- |
| `/session` | POST, GET, DELETE | — |
| `/users` | POST | PATCH, DELETE |
| `/items` | GET, POST (admin) | GET, PATCH, DELETE |
| `/users/:user_id/recipes` | GET, POST | GET, PATCH, DELETE |
| `/users/:user_id/recipes/:recipe_id/recipe_items` | GET, POST | GET, PATCH, DELETE |
| `/users/:user_id/favorite_items` | GET, POST | GET, DELETE |
| `/users/:user_id/food_log_entries` | GET, POST | GET, PATCH, DELETE |

- List responses include records with IDs and pagination metadata. Use `page` and `per_page` (default 20, maximum 100). A favorite or ingredient has a membership ID distinct from `item.id`.
- Log a portion with `{"item_id": 1, "grams": 125.25, "eaten_on": "2026-03-16"}`. Use a recipe ID instead of an item ID for a recipe. To switch sources, send both fields and set the old one to `null`. Grams must be positive with at most two decimal places. Filter the log by `eaten_on=YYYY-MM-DD`.
- Retiring a recipe or item hides it from active lists. Existing logs retain their nutrition and can still display source details.
- Successful JSON responses have code 0. Deletion returns 204. Invalid input returns 400, unauthenticated access 401, a different user's path 403 and missing or inaccessible records 404.

## Nutrition and tracking

Use `GET /items?search=milk` for a literal name search and `GET /items/:id/nutrition?grams=125` for a weighed portion. Energy is in kcal. Fat, carbohydrate, fiber, protein and salt are in grams.

All paths in this table follow `/api/v1/users/:user_id`. Dates are calendar dates in `YYYY-MM-DD` format.

| Request | Details |
| --- | --- |
| GET `recipes/:id/nutrition` | Total nutrients, batch weight and per 100 g values. Set `cooked_weight_grams` on a recipe to override the ingredient weight sum. |
| GET, PUT `nutrition_goals` | Replace daily goals with a nonempty subset of `calories`, `fat`, `carbohydrate`, `fiber`, `protein`, `salt`. Omitted targets are cleared. |
| GET `nutrition/daily?date=2026-03-16` | Consumed, goal and remaining for each nutrient. A negative remainder indicates an exceeded goal. |
| GET `nutrition/summary` and `nutrition/history` | Supply `from` and `to` for up to 366 inclusive days. Totals and daily averages include empty days. History returns daily rows. |
| GET `items/recent` and `items/frequent` | Active items logged directly by the current user. |
| POST `food_log_entries/:id/duplicate` | Send a destination date in `to`. |
| POST `food_log_entries/copy_day` | Send different `from` and `to` dates. Copies append to existing entries. |
| POST `recipes/:id/duplicate` | Send a new `name` to copy a recipe with its ingredients. |
| GET, POST `favorite_recipes` | Save with `recipe_id`. DELETE `favorite_recipes/:id` using the favorite ID. |
| GET, POST `weight_entries` | Send `kilograms` and `measured_on`, once per day. PATCH or DELETE `weight_entries/:id`. |
| GET, DELETE `sessions` | List sessions or revoke all of them. DELETE `sessions/:id` revokes one. |
| GET `export` | Download the account's private JSON data. Store the file securely. |

- Define `serving_name` and `serving_grams` together on items or recipes. When logging, use either `grams` or `servings`. Optionally set `meal` to `breakfast`, `lunch`, `dinner` or `snack`.
- Both food log copy endpoints require an `Idempotency-Key` header. Use a unique value per operation and reuse it for retries. Each copy retains the original weight, meal and nutrient basis.
- Logs preserve nutrition when an item or recipe changes. Reweighing uses the stored basis. Switching sources captures a new one. Pre-existing entries use the values available at migration time. Entries without a usable batch weight have null nutrition and count towards `unknown_entries` in reports.

Unreported nutrients stay null. In daily, history and summary responses, `missing_counts` counts incomplete entries separately for each nutrient. When the count is positive, consumed amounts and totals are known subtotals. Remaining targets and daily averages for that nutrient are null. A measured zero is complete.

## Barcode lookup

Save the label's barcode as a **string** on a catalog item. GTIN-8, UPC-A, EAN-13 and GTIN-14 check digits are validated. Equivalent zero-padded codes match the same active item. PATCH with `"barcode": null` to remove it.

Sign in and call `GET /api/v1/items/barcode_lookup?barcode=3017620422003`. The default lookup stays local. On a miss, enter the label manually or add `&external=true` to allow a query to [Open Food Facts](https://world.openfoodfacts.org/). Only the barcode goes into the product query. Local matches always take precedence.

- `local` returns the saved item. `not_found` means there is no match and `unavailable` means the provider failed.
- `suggestion` returns unverified product data with a source link. Verify the package, missing fields and **100 g vs 100 ml** before saving. No automatic import occurs. External results and misses are cached for an hour when caching is enabled.
- Display the source and link alongside suggestions. See [Open Food Facts data and licensing](https://world.openfoodfacts.org/data) for attribution and reuse terms.

## Password recovery

POST `/api/v1/password_resets` with `email` returns 202 for both registered and unknown addresses. PATCH the same path with `token` and a new `password` in the JSON body. A successful reset returns 204 and revokes all sessions. The emailed token lasts 15 minutes and can be used once.

Development mail is written to the ignored `tmp/mail` directory. Treat it as sensitive. Production requires a running Solid Queue worker and a configured mail sender. Set `MAIL_FROM`, `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME` and `SMTP_PASSWORD` through the deployment environment.

## Verification

```sh
ruby bin/rspec
ruby bin/rubocop
ruby bin/brakeman --no-pager
ruby bin/bundler-audit
```

CI requires full line and branch coverage. For the live suite, start the development server and use a dedicated local admin account. Set `BRUNO_ADMIN_EMAIL` and `BRUNO_ADMIN_PASSWORD` in the Bruno process environment or in a private `bruno/.env` file. With the Bruno CLI installed, run the following from the repository root.

```sh
cd bruno
bru run --env local --bail
```

The collection creates a test item and a separate temporary user, exercises both roles, deletes the temporary user, retires the item and logs out. Use an isolated development database. A failed run can leave test data behind.
