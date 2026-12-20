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
- Retiring a recipe or item hides it from active lists. Logged entries reference their sources, so later edits can change the details you see. The API does not snapshot nutrients or calculate daily totals.
- Successful JSON responses have code 0. Deletion returns 204. Invalid input returns 400, unauthenticated access 401, a different user's path 403 and missing or inaccessible records 404.

## Verification

```sh
ruby bin/rspec
ruby bin/rubocop
ruby bin/brakeman --no-pager
ruby bin/bundler-audit
```

CI requires full line and branch coverage. For the live suite, start the development server and use a dedicated local admin account. Set `BRUNO_ADMIN_EMAIL` and `BRUNO_ADMIN_PASSWORD` in the Bruno process environment. With the Bruno CLI installed, run the following from the repository root.

```sh
cd bruno
bru run --env local --bail
```

The collection creates a test item and a separate temporary user, exercises both roles, deletes the temporary user, retires the item and logs out. Use an isolated development database. A failed run can leave test data behind.
