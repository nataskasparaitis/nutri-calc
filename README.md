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

After pulling database changes, run `ruby bin/rails db:prepare`. Development reloads
clear cached columns. If a running preview still reports an error after a migration,
restart the Rails server and check the diary before submitting the entry again.

## Food categories

Filter the catalog, favorites, recent and frequent foods with `category`, for example
`GET /api/v1/items?category=dairy`. Omitting the filter returns every category.
Admins can correct the category in the food editor. New listings use their shop
department when available and Lithuanian name rules otherwise.

### Restaurant menus

Select **Foods → Restaurants**, then choose a restaurant. The API accepts
`GET /api/v1/items?category=restaurants&restaurant=McDonald%27s`. The
`available_restaurants` field lists the restaurants in the current collection
before search and pagination. Public menus and personal collections use the same filters.

Admins can create menu items by selecting Restaurants in the food editor and entering
the restaurant, item name and nutrition for **one order of the listed size**. The API
uses `restaurant`, `category: "restaurants"` and the five `*_per_portion` fields.
Leave unavailable values blank. Where present, `menu_url` and `menu_note` show the
source and explain estimates or exclusions.

Send `portions: 1` for one order or `portions: 0.5` for half. The nutrition preview,
diary edits, copies and reports all use this unit. Saved entries retain the original
portion label. The app does not infer a weight from restaurant nutrition. Pickers
that require grocery items use `groceries_only=true` to exclude these menu entries.

Imported restaurants with only a measured label return `menu_basis: "grams"`.
Send `grams` for these dishes. Their values are per 100 g and never represent a
whole order. Saved order snapshots keep their original units.

KFC imports prefer restaurant labels. For unlabelled sealed drinks, the reviewed
Lithuanian panels in `Menus::PackagedDrink` require an exact variant and volume.
Recheck the linked sources when recipes change. Fountain drinks and ambiguous
flavours do not use this fallback.

KFC combination details include `menu_choices`. To log a meal, submit `portions`
and `menu_components`, an array of up to 16 distinct choices, each with
`item_id` and either `grams` or `portions` for one meal. The server sums the
selected components, preserves unknowns and freezes the result on the entry.
Editing the meal count scales that snapshot.

Menu imports also check sealed products without a panel against reviewed shop listings
and unambiguous product barcodes. A local grocery must have the same size, label unit
and a complete panel. Exact published values for selected packs are in
`Menus::RetailMatch`. The nutrition source retains the URL and any matching grocery ID.

Fresh Post renders its menu after location selection. From `frontend/`, run
`npm ci` and `npx playwright install chromium` before using its importer on the
host. A clean browser reads the public menus, keeping one row per product ID.
Links open the location picker because availability varies by shop.
No sign-in or purchase is involved.

#### Import a Lithuanian menu

Run `bin/rails "menus:import[hesburger]"` to preview a refresh. Set `APPLY=1`
to write the results. Each run downloads the public menu before starting a
database transaction. Review the counts and skipped URLs in the JSON report.
Reusing a menu URL updates the existing item. Retired entries and manually
corrected labels are protected. A missing listing never deletes a saved item.

| Source | Menu |
| --- | --- |
| `hesburger` | [Hesburger](https://www.hesburger.lt/maistin---vert---ir-alergenai) |
| `burger_king` | [Burger King](https://www.burgerking.lt/meniu/) |
| `kfc` | [KFC](https://kfc.lt/meniu/) |
| `hesekebab` | [Döner HeseKebab & Gyros](https://www.hesburger.lt/doner-hesekebab-----gyros/gaminiai) |
| `caffeine` | [Caffeine](https://caffeine.lt/produktu-sudetys/) |
| `crustum` | [Crustum](https://www.crustum.lt/gaminiai?id=1) |
| `subway` | [Subway](https://mysubway.lt/menu) |
| `ali` | [ALI šokoladinė](https://alisokoladine.lt/collections/all) |
| `mon_ami` | [Mon Ami](https://monami.lt/) |
| `zen_bowl` | [ZenBowl](https://www.zenbowl.lt/menu) |
| `sushi_grill` | [Sushi & Grill Ringaudai](https://sushiandgrillringaudai.lt/meniu/) |
| `picomatas` | [Picomatas](https://www.picomatas.lt/) |
| `dodo` | [Dodo Pizza (Vilnius, Antakalnio)](https://new-food.bolt.eu/lt-lt/9-vilnius/restaurant/129965-dodo-pizza-antakalnio-g) |
| `fresh_post` | [Fresh Post](https://freshpost.lt/) |
| `birzu_duona` | [Biržų duona](https://www.birzuduona.lt/gaminame/) |

Subway uses the [Lithuanian nutrition sheet](https://mysubway.sk/pdf/lt/nutrition.pdf).
Install `pdftotext` from `poppler-utils` or use the copy bundled with Git for
Windows in its standard location. The importer matches current menu names to
the sheet and doubles only a standard 15 cm sandwich for the 30 cm option.

An item can have a photo and a source link even when the restaurant omits its
nutrition or portion size. The note explains missing values. Reference figures
per 100 g stay separate from the totals for one order.

For mixed boxes without a single label, select the matching foods from the same
menu and enter just the amounts you ate. A portion with a published weight can
also be measured in grams. For combined meals, enter the contents of one meal
and the number of portions. The diary saves the estimated breakdown and keeps
any missing nutrient unknown.

For an unlabelled restaurant order, choose **Estimate from ingredients** if you
know the ingredients and amounts. Enter the portions made by the full batch and
the number you ate. Add up to 16 different groceries with calorie labels in grams,
millilitres or named servings. Each estimate belongs to one diary entry and
leaves the restaurant listing unchanged. Without measurements you can still log
the order with its nutrients unknown.

### Favorites and sorting

Food lists and item details include `favorite_count`, the total number of people
who saved the food. The heart shows this number from one onward. Its fill reflects
the signed-in user's own favorites. The catalog, Favorites and individual categories
sort by most saves before pagination. Search prioritizes relevance, then saves.
Without a category filter, Recent and Frequent keep the user's history order for equally relevant results.
The signed-in `favorite_items`, `items/recent` and `items/frequent` endpoints accept the same
`search` and `category` parameters as the catalog. Search narrows the user's active collection before
pagination. Available categories still describe the entire collection.

After upgrading an existing catalog, preview `ruby bin/rails catalog:categorize`.
Run with `APPLY=1` to classify items still in Other foods. This leaves specific
categories unchanged. Unrecognized names stay in Other foods for manual review.

## First use

1. Open `bruno` as a collection, choose **local**, and send **Register** with your own email, nickname and a unique password of at least 12 characters. For a permanent account reference private Bruno variables in the body. Never save a real password in a tracked file. Registration sets a signed session cookie.
2. To maintain the shared catalog, grant your local account access from a second shell using the same database settings. Replace the sample address with the registered email.
   ```sh
   ruby bin/rails users:make_admin EMAIL=you@example.com
   ```
   Revoke it with `ruby bin/rails users:remove_admin EMAIL=you@example.com`. API requests cannot grant roles. Any current admin may edit or retire shared catalog foods, including ones whose creator has left. Creator IDs are for attribution.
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

## Search

Use `GET /items?search=piknik` for foods and linked shop names. The same `search`
parameter searches recipe names and descriptions on `/users/:user_id/recipes`,
`/users/:user_id/favorite_recipes` and `/public_recipes`. Each list keeps its
visibility rules and filters. Results are ranked before pagination.

- Exact names and whole words come first, followed by partial and close spellings.
  Spaces, hyphens and Lithuanian accents are optional in names. For example,
  `piknik` finds PIK-NIK before Pikniko. Word order can vary.
- Common Lithuanian food nouns also match across cases and plurals. For example,
  `sultys cido` finds CIDO sulčių gėrimas, and `obuolys` finds recipes with
  obuoliais in their name or description. Only whole words in the
  [food vocabulary](app/domain/search/lithuanian.rb) gain these matches.
  Literal whole words rank higher. Pack sizes and barcodes still match exactly.
- Words of 4–64 letters can match a nearby spelling even when a literal result
  exists. Trigram overlap, adjacent swaps and a limit on edits reduce false matches.
- For foods, an explicit unit constrains the package total and dimension.
  Try `varske 200g`, `cola 2l` or `cloa 2,0 l`. A trailing number such as
  `2000` or `1.5` can match a literal number or a pack size. Integers mean
  grams or millilitres and decimals mean kilograms or litres. Measurements
  and valid GTIN barcodes are never typo-corrected.

## Nutrition and tracking

Use `GET /items/:id/nutrition?grams=125` for a weighed portion. Energy is in kcal. Fat, carbohydrate, protein and salt are in grams.

All paths in this table follow `/api/v1/users/:user_id`. Dates are calendar dates in `YYYY-MM-DD` format.

| Request | Details |
| --- | --- |
| GET `recipes/:id/nutrition` | Total nutrients, batch weight and per 100 g values. Set `cooked_weight_grams` on a recipe to override the ingredient weight sum. |
| GET, PUT, DELETE `nutrition_goals` | PUT replaces goals with a nonempty subset of `calories`, `fat`, `carbohydrate`, `protein`, `salt`. Omitted targets are cleared. DELETE clears all goals and keeps logged food intact. |
| GET `nutrition/daily?date=2026-03-16` | Consumed, goal and remaining for each nutrient. A negative remainder indicates an exceeded goal. |
| GET `nutrition/summary` and `nutrition/history` | Supply `from` and `to` for up to 366 inclusive days. Totals and daily averages include empty days. History returns daily rows. |
| GET `items/recent` and `items/frequent` | Active items logged directly by the current user. |
| POST `food_log_entries/:id/duplicate` | Send a destination date in `to`. |
| POST `food_log_entries/copy_day` | Send different `from` and `to` dates. Copies append to existing entries. |
| POST `recipes/:id/duplicate` | Send a new `name` to copy a recipe with its ingredients. |
| GET, POST `favorite_recipes` | Save with `recipe_id`. DELETE `favorite_recipes/:id` using the favorite ID. |
| GET, POST `weight_entries` | Send `kilograms` and `measured_on`, once per day. PATCH or DELETE `weight_entries/:id`. |
| GET, DELETE `sessions` | List sessions or revoke all of them. DELETE `sessions/:id` revokes one. |
| GET `export` | Download private JSON including owned grocery lists and items, current membership list IDs, your comments on accessible lists, watches and notifications. Other members' comments and lists they own are excluded. Store the file securely. |

- Set a recipe’s `image_url` to an HTTPS link without credentials, or clear it with `null` or a blank string. `ingredient_image_urls` lists up to four distinct photos of active ingredients, heaviest first. The website uses these when the custom photo is missing or fails to load. Absent photo fields are omitted from responses.
- Items can have several measures. On item creation or update, send `"serving_sizes": [{"name":"Tomato","grams":120},{"name":"Slice","grams":20}]` to replace the set or `[]` to clear it. Each name must be distinct. The first size is the default for older clients. Single servings on foods and recipes still accept `serving_name` and `serving_grams` together.
- For a per-100 ml label, use `"serving_sizes": [{"name":"Shot","millilitres":25},{"name":"Glass","millilitres":125}]` or a single `serving_name` with `serving_millilitres`. Choose the actual volume of each measure. All sizes for one item must use the same unit. Sending `{"serving_name":"Shot","servings":2}` with the diary item and date logs 50 ml in this example. Saved entries keep their original measures when a label changes.
- To log three slices, send `"serving_name":"Slice","servings":3`. The server uses the saved weight for that name. When logging by weight, use either `grams` or `servings`. The entry’s `measure` saves pack size, serving definition and any selected serving count for edits and copies. Older entries without this snapshot use the current label when selecting a measure. Optionally set `meal` to `breakfast`, `lunch`, `dinner` or `snack`.
- Both food log copy endpoints require an `Idempotency-Key` header. Use a unique value per operation and reuse it for retries. Each copy retains the original weight, meal and nutrient basis.
- Logs preserve known nutrient values when an item or recipe changes. Reweighing uses the stored basis. Switching sources captures a new one. Entries without a usable batch weight or batch fraction have null nutrition and count towards `unknown_entries` in reports.

Unreported nutrients stay null. In daily, history and summary responses, `missing_counts` counts incomplete entries separately for each nutrient. When the count is positive, consumed amounts and totals are known subtotals. Remaining targets and daily averages for that nutrient are null. A measured zero is complete.

### Recover missing diary nutrition

When a food label changes, NutriCalc checks entries with missing values for that item. It can fill a blank only from an active food with the same ID and unit when every saved value still matches, including zero. It skips estimates and never guesses a conversion between grams and millilitres. Once filled, a value stays fixed.

Recipe logs use their saved ingredients, amounts, extras and cooked weight. A nutrient total becomes available only when all ingredients used in that batch supply it. Old logs without an ingredient breakdown stay unchanged. A change to a saved ingredient label invalidates the batch version, so reload the portion before submitting further ingredient changes.

After migrating an existing database, run the preview, then apply once to fill available labels and index unresolved entries. Repeat after any bulk SQL import that bypasses Rails callbacks.

```sh
bin/rails diary:repair_nutrition
APPLY=1 bin/rails diary:repair_nutrition
```

The task reports changed entries, individual nutrient values and remaining incomplete labels. It processes 200 entries per transaction and can be safely repeated. The private export lists filled fields in `nutrition_snapshot.recovered_nutrients` for direct foods and on each repaired ingredient in `nutrition_snapshot.batch.ingredients` for recipe logs.

### Adjust ingredients for one diary entry

New food and recipe logs start at **100 g** or **100 ml** with no fraction selected. Tap a fraction again to return to 100. For a named serving, type the count or use the arrow to pick one.

Choose **¼**, **½**, **¾** or **Whole** to follow the batch weight as you change ingredients, or enter exact grams to keep the portion fixed. A cooked weight or named serving is optional. Missing labels leave the affected nutrients unknown. Expand the notice to see which ingredients are missing values.

Choose **Adjust ingredients** in the recipe log or diary editor. Enter amounts for the entire batch, then choose the portion you ate. For a food with a saved serving size, select a measure such as **Slice** and choose or type a count. Changing four 25 g slices to three uses 75 g for this entry and leaves the recipe unchanged. If the recipe has a cooked weight, use the measured yield for this batch.

- Read `batch` from `GET recipes/:id/nutrition` when creating an entry or from `GET food_log_entries/:id` when editing it. Send its `version` as `batch_version` and amounts keyed by item ID. A stale version returns 409.
- Send each item in one map only. For example, `{"ingredient_servings":{"42":{"serving_name":"Slice","servings":3}},"ingredient_grams":{"51":60}}` uses three slices of bread and 60 g of jam. Choose names from the ingredient's `serving_sizes`. The server uses the saved weight or volume and rejects counts that would require rounding the result beyond two decimal places. The selected size and count are returned in `measure`.
- Omitted ingredients retain their amounts. Zero skips an ingredient. Keep at least one positive amount and use up to two decimals. An optional `cooked_weight_grams` applies only to this entry.
- Choose **Add ingredient** to include another food in this log. Food search results include an `ingredient_version`. Send it in `extra_ingredients` alongside the amount, for example `{"extra_ingredients":{"81":"<ingredient_version>"},"ingredient_grams":{"81":25}}`. The API reads labels from the catalog, checks the version and rejects duplicate item IDs. A changed or retired food returns 409. Use the same payload for cost estimates.
- After saving, the entry's batch marks each addition with `extra: true`. Edit it using the saved batch version and the usual amount maps. Send zero to remove it. Copying an entry preserves its extras and labels. The saved recipe stays unchanged.
- Supply `grams` or `servings` for a portion. With adjustments and no explicit portion, new and whole-batch entries follow the new yield. Partial entries keep their previous grams.
- New recipe logs preserve ingredient weights, labels and serving sizes. Older batches without serving sizes keep their original units. Open **Estimate cost** when logging or editing a recipe to price the ingredients for that meal. Prices reflect current offers, even for an older meal.
- For a read-only estimate of adjusted amounts, use `POST recipes/:id/cost` with `store_id`, or `POST recipes/:id/costs` for a comparison. Send the same `batch_version`, ingredient maps, optional cooked weight and portion `grams` as the log. Add `food_log_entry_id` and use the version from that entry to price its saved ingredients after the original recipe has changed. A diary entry uses its stored yield and has no separate named serving price.
- Ingredients at zero grams are excluded from both the total and the missing price list. Each store uses the pack quantities needed for the batch to check discount eligibility. The estimate charges only for the amounts used.

## Store prices and shopping

Run `ruby bin/rails db:seed` after migrating to create the six store directory entries. A store ID identifies one source and area. An empty area denotes the national listing. Prices are in euro cents and unit rates are in euros. A check stays fresh for at most 48 hours. A missing value conveys unknown data. Never use zero as a placeholder.

- Bruno folders 01–07 set up a catalog item, two listings and price observations. They cover exact comparisons, alternative foods, promotion sources and an admin import preview. Folder 08 contains individual requests that skip automatic collection runs.
### Repeatable catalog runs

As an administrator, open **Stores & offers → Catalog dashboard** (`/catalog`). Choose a store and task, then use **Preview** to check the results safely. **Apply changes** starts a separate run after confirmation. Use **View listings** to inspect individual outcomes. The duplicate report only suggests matches. It never merges foods.

The dashboard tracks runs started here or with the Rails commands below. Development runs dashboard jobs inside the Rails server. Keep that server running while jobs are active. Production needs a Solid Queue worker.

Run `bin/rails catalog:status` for recent checkpoints and `bin/rails catalog:duplicates` to review possible duplicates. Both commands are read-only.

Set `ADMIN_EMAIL` in your shell to the address of an existing administrator. Run `bin/rails "catalog:import[rimi]"` to preview one source or `bin/rails catalog:import` for all enabled national sources. Valid sources are `rimi`, `barbora`, `lastmile` (IKI online), `maxima`, `iki` and `lidl`. The latter three cover individual promotions only.

The default preview writes progress records only. Set `APPLY=1` for the command that should publish, then unset it. A new run discovers additions and skips existing store codes. Unknown nutrition stays blank. Uncertain matches are held for review.

Imports remember a linked product by its store and listing ID, including listings
moved during duplicate cleanup. For a new ID, a verified barcode takes priority.
Otherwise the importer compares the food name and its confirmed shop names,
including spelling variants such as `lyd. sūrelis` and `lydytas sūrelis`. A link
requires one active match, equivalent wording or a very close photo with matching
product terms, the same measured pack and count, and matching calories plus at
least two macronutrients on the same label basis.
Every shared nutrient must agree. Linking adds the listing and its price while
preserving the existing food.

Similar photos can bring up additional candidates, and very different photos
can send an otherwise exact name match to review. A photo alone cannot link a
listing. The importer never combines two existing foods. Open **View listings** to find
held products. For a supported product URL, use the manual import preview to
inspect candidate foods and choose whether to link or create a separate food.
Preview runs compare against saved foods and cannot see new foods from another
preview that has yet to be applied.

#### Visual matching

Install [ImageMagick](https://imagemagick.org/download/) with JPEG, PNG and WebP support
on the Rails worker. The container includes it. Linux uses `convert`. On Windows
use the portable build at `.bundle/imagemagick/magick.exe`. To select another
executable, set `CATALOG_IMAGE_TOOL` to its path, without arguments.

Run `bin/rails catalog:index_photos` to count pending photos. Set `APPLY=1` for the
same command to index them. It prints progress per host. A restart skips completed
URLs and retries failures. A retailer refusal or eight consecutive failures stop
that host for the run. Wait for access to recover before retrying. This task only
writes the photo cache. It never changes foods, prices or store links.

Admins can follow the latest run in **Catalog dashboard → Photo indexing**.
The dashboard refreshes every five seconds. Checked photos include failures.
Expand **By store** to see which sources still have work or refused requests.
The time estimate follows the slowest active store after its first ten checks.

After the run stops, **Retry failed photos** queues one background pass over
the failed URL keys. Keep the job worker running. Retired foods and replaced
links drop out of the retry list, and cached photos need no download. Wait
for a refusing store to recover before retrying. Unattempted photos are separate
from failures. Run the same command with `APPLY=1` to cover those as well.
The dashboard marks a worker as interrupted after ten minutes without progress.

The worker accepts approved HTTPS product paths, decodes a bounded first frame,
trims the white border and stores a 770-byte fingerprint of the shape and colours.
Original photos are discarded. A changed URL uses a new cache key. Replacing the
bytes at an unchanged URL will not invalidate that key. Applied imports and product
refreshes populate the cache. Manual changes and approved photos are indexed
after commit through Active Job. Previews compare new photos without saving them.
Price refreshes skip photos. If a photo is missing or unreadable, text, pack and
nutrition checks still run.

Use `bin/rails "catalog:pause[42]"`, `bin/rails "catalog:resume[42]"` or `bin/rails "catalog:cancel[42]"` with the run ID from status. Resume keeps the original preview or publish mode. Completed listings survive a restart. Incomplete discovery may re-read indexes. The database ignores repeated listing IDs. Paused jobs reserve their store until resumed or cancelled. A worker silent for ten minutes can be reclaimed.

Use `bin/rails "catalog:refresh_prices[barbora]"` for new price observations and `bin/rails "catalog:refresh_products[rimi]"` for nutrition, images and missing package information. Omit the store to check all enabled national sources. Both accept the same `ADMIN_EMAIL` and `APPLY` settings. Product updates preserve manually entered values. Older items without an import baseline only gain missing information. Changed identities and packages require review. Existing offers stay in price history. Removed products and offers missing from a current flyer appear as unavailable. Temporary download failures can be retried.

Product refresh also checks explicit GTIN, EAN and barcode fields in verified product
metadata. A missing barcode can be recovered only when the listing, food title
and measured pack agree, the check digit is valid and no existing code or
known nutrient conflicts. Retailer SKUs never supply barcodes. Review the
preview before using `APPLY=1`, then rerun nutrition matching for recovered codes.

### Manufacturer labels

Save manufacturer product records as local JSON Lines, one object per line.
Include the local item ID and a public HTTPS product link. Copy the name, package,
optional GTIN and nutrition fields from the manufacturer's structured product data.
The following is a synthetic example.

```json
{"item_id":42,"name":"Rye bread","url":"https://bakery.example/rye","quantity":"500 g","nutrition":{"servingSize":"100 g","calories":"237 kcal","fatContent":"2 g","carbohydrateContent":"43 g","proteinContent":"9 g","saltContent":"0.6 g"}}
```

Set `LABEL_FILE` to the file path and run `bin/rails catalog:manufacturer_labels`.
Preview first. With `APPLY=1`, compatible rows go to the admin review queue.
Keep the manufacturer's exact 100 g or 100 ml basis and include units. Omit
unknown values. Sodium is not interpreted as salt. The URLs are source links
for review and the importer reads only the local file.

### Individual retailer previews

- Start a private preview with `POST /retail_imports` using `store_id`, `url` and `max_products` (defaults to five). Development runs Active Job in process. Production needs Solid Queue workers and the recurring scheduler. Check `GET /retail_imports/:id` until ready. Check the completion flag, row states, missing nutrients and conflicts. The retry endpoint only retries failures.
- Use `GET /listing_reviews` for the queue. Choose `link` to keep an existing item, `separate` to create one or `reject` to reject a candidate. Include the current revision when replacing a decision. For publication send the review revision and import row ID to `POST /retail_imports/:id/confirm`. Check each result. Corrections can supply a name, image URL, barcode, package fields or nutrient values for a new item. Existing catalog edits are preserved.
- Rimi and Barbora use public grocery pages. IKI, Maxima and Lidl use individually priced promotions with bounded validity. Unclear offers, unsupported markup and missing coverage can appear in the preview. LastMile accepts public IKI product links for the online catalog only. It verifies the IKI seller and product code. Prices and stock can vary by delivery address, so area-specific LastMile imports remain disabled. Per-volume nutrition is never treated as per-weight nutrition. The directory reports `imports_available` per source.
- Preview and refresh jobs reuse connections within each job and space request starts by at least one second per host in each worker process. Import previews prioritize comparable names and packs, including equivalent quantities such as 0.5 kg and 500 g. A suggested match still needs review. Only compare stores with verified coverage. The scheduler checks every 15 minutes. Each store processes up to 25–100 listings per run with a ten-minute budget and one download per shared leaflet. The refresh status reports theoretical capacity over 48 hours. Slow or unavailable providers reduce actual throughput.
- Compare a specific pack via `GET /items/:id/offers`. Pass `packs`, `store_id`, `area`, `channel`, or comma-separated `cards` and `coupons`. Card identifiers include `rimi`, `aciu`, `iki` and `lidl_plus`. Compare reviewed substitutes via `GET /alternative_groups/:id/offers`, optionally with `rank=protein_cost`.
- Recipe costs use grams consumed. Set `store_id` and optional `grams` on `GET /users/:user_id/recipes/:id/cost`. Use `costs` to compare stores. Partial estimates stay separate. Recipe visibility defaults to private. Public links use `/public_recipes/:id`. Filter the public index with `search`, comma-separated `item_ids` and bounds such as `min_protein=50`.
- Each grocery list is private until people join. The owner invites an existing user by nickname with `POST /grocery_lists/:id/members`. The recipient can see pending invitations at `GET /grocery_invitations`. Send `PATCH /grocery_invitations/:id` with `{"accept":true}` to join or `DELETE` to decline. The owner can revoke a pending invitation or remove a member. Existing members retain access after migration.
- Check items as you shop. **Complete my trip** saves only your checked items across every page. Unchecked items and other shoppers’ checks stay on the shared list. Older checks without a buyer stay visible until someone unchecks and checks them again. Completed items keep their original names and quantities. A deleted account appears as “Former member”.
- `GET /grocery_lists/:id/grocery_items` returns the current shopper's `checkout.count` and `checkout.revision`. Send that revision as `revision` to `POST /grocery_lists/:id/trips`. On 409 refresh before trying again. Members can browse `GET /grocery_lists/:id/trips` and open `GET /grocery_lists/:id/trips/:trip_id` for the items. Both endpoints paginate. Personal exports include your own completed trips in groups you still belong to.
- Bruno folders 21 and 22 cover lists, individual purchases, comments, basket totals and price alerts. Pass comma-separated `store_ids` and `split=true` to `GET /grocery_lists/:id/basket` for a whole-package comparison. Unchecked lines without a compatible product appear as missing. Fees and travel are excluded.
- A price watch with no target tracks new discounts. Eligible, time-limited flyer deals count even if the regular price is unknown. In that case `promotion` is true and `savings_cents` is null. A standalone catalog price needs evidence of a discount. Multibuy alerts show the required pack count. Otherwise `target_cents` sets an inclusive threshold per `pack`, `kg`, `litre` or `piece`. Notifications stay in the account's private inbox.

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

## Deployment settings

The optional Kamal configuration uses one amd64 host, a TLS proxy and a Solid Queue worker in Puma. Supply the server address in `DEPLOY_SERVER`, public DNS name in `APP_HOST`, image path in `DEPLOY_IMAGE`, registry host in `DEPLOY_REGISTRY` and registry username in `DEPLOY_REGISTRY_USER`. The app needs `DB_HOST`, `SMTP_ADDRESS` and `MAIL_FROM`. Override ports with `DB_PORT` and `SMTP_PORT` if needed.

Provide `KAMAL_REGISTRY_PASSWORD`, `RAILS_MASTER_KEY`, `NUTRI_CALC_DATABASE_PASSWORD`, `SMTP_USERNAME` and `SMTP_PASSWORD` through private Kamal secrets. Provision the production databases described in `config/database.yml` and grant the application user access. Check DNS, TLS reachability, mail delivery and backups before going live. The API stores image URLs only.

## Isolated Bruno verification

The GitHub Actions `bruno` job uses its own MySQL service, a temporary collection, a loopback server on an allocated port and an ephemeral admin. Saved Rimi pages exercise import and approval. The manual requests in folder 08 are enabled only by the fixture environment. The local collection continues to skip them. No development credentials are needed.

For a local run, set `RAILS_ENV=test` and `BRUNO_TEST=1` in a fresh shell. Use a MySQL account with access to `nutri_calc_bruno_test` and leave `DATABASE_URL` unset. Install Node 24, then run these commands from the repository root.

```sh
npm install --prefix tmp/bruno-cli --no-audit --no-fund @usebruno/cli@4.4.0
ruby bin/rails db:prepare db:seed
bundle exec ruby spec/bruno_runner.rb
```

The test database can retain sample products, prices and review history. Keep it separate from personal data.

## Website

See the [React workspace](frontend/README.md) for local setup, tests and build instructions.

### Nutrition recovery

Run `bin/rails catalog:recover_packs` to preview missing package dimensions before matching
nutrition. Repeat with `APPLY=1` after inspecting the proposed weights and volumes.
The food and every linked shop must agree on a single explicit package size.
Known measurements, ambiguous ranges, loose weight prices and historical offers
stay unchanged. Use `catalog:repair_packs` separately for explicit net weights on
foods that already have a volume.

Open the admin Catalog dashboard and choose **Missing nutrition** for a shop.
Preview before applying. Nutrition recovery only visits linked products with gaps in the five tracked nutrients. A measured zero counts as known.
The same checkpointed job runs with `bin/rails catalog:recover_nutrition[rimi]` and
the usual `ADMIN_EMAIL` and optional `APPLY=1` settings. It does not update prices.
Source labels, original values and fill decisions are retained in nutrition matches.
Incomplete labels keep unknown values. Existing values, including zero, take priority.
When a source provides only a volume label, use `millilitres` instead of `grams` in
portion requests. A gram-based recipe needs both pack measurements to scale it.

Choose **Other shops & Open Food Facts** or `bin/rails catalog:find_nutrition[rimi]`
to compare missing labels with other catalog products and look up verified barcodes.
An exact barcode requires a compatible pack and explicit label unit. Similar names
always need review. The job contacts [Open Food Facts](https://world.openfoodfacts.org/)
for barcodes only. Shop workers share a five-second interval per process and cache results.
Run one matching process per IP to stay within the [product request limit](https://openfoodfacts.github.io/documentation/docs/Product-Opener/api/)
and use a local extract for bulk comparisons.
To compare names without a barcode, optionally set `OFF_PRODUCTS_JSONL` to a local
regional extract of the [Open Food Facts dataset](https://world.openfoodfacts.org/data)
(one product object per line, uncompressed). Use a small subset such as Lithuania,
as the index is held in memory per active shop. Retain attribution and follow
[ODbL](https://opendatacommons.org/licenses/odbl/) for reused data.

### Prepare a regional extract

Set `OFF_PRODUCTS_JSONL=tmp/regional-facts.jsonl` in the environment of the command
and workers. Run `bin/rails catalog:download_facts` from the project root with curl
installed. Allow space for the global gzip file (over 14 GB in December 2026),
any previous download and the compact extract. The task streams local rows and
keeps Lithuania by default. To include nearby markets set
`OFF_MARKETS=en:lithuania,en:latvia,en:estonia,en:poland`. To reuse a local
JSONL or JSONL.gz download, set `OFF_DUMP` to its path and run
`bin/rails catalog:extract_facts`. Extraction replaces the regional file only
after a successful pass with usable labels. Neither task changes foods.

The extractor and barcode lookup read both legacy `nutriments` and newer
`nutrition.input_sets` records. When input sets are present, only one unambiguous
as-sold packaging panel per 100 g or 100 ml qualifies. Estimates, prepared or
per-serving values, inequalities and computed-only amounts are skipped. The
extract keeps the original reference unit alongside the legacy nutrient keys.
Existing extracts remain usable. Rebuild from the original export with
`bin/rails catalog:extract_facts` to include previously skipped labels, or use
`bin/rails catalog:download_facts` if you no longer have the archive.

Preview `bin/rails catalog:find_nutrition` with the extract configured, then run
with `APPLY=1` to queue name matches for review. A similar name alone never
authorizes a fill. Retain the Open Food Facts attribution on derivative data.

From **Catalog dashboard → Review nutrition**, compare the two labels, check the
source and pack, then fill missing values or dismiss the suggestion. Known values
stay unchanged. A change to the target or the suggested catalog label blocks
acceptance. The API exposes the queue at `GET /api/v1/nutrition_matches` and
takes `{"decision":"accept"}` or `{"decision":"dismiss"}` at
`PATCH /api/v1/nutrition_matches/:id`. Both calls require an administrator.

Preview other pack sizes with `bin/rails catalog:suggest_sizes`. Run with
`APPLY=1` to queue suggestions only. The entire wording before a single trailing
size must match. A known barcode conflict, incompatible units or conflicting
complete labels block a suggestion. The target size may only be present in its
title. Check brand, variant and formulation before accepting. A different pack
does not change the quantities on the per-100 label.

### Optional raw produce estimates

Run `bin/rails catalog:suggest_estimates` for a preview. Set `APPLY=1` to queue
eligible foods. An admin must select **Use estimate** in **Review nutrition**
before any values change. Use only for plain raw produce and weigh the edible
part. Each linked listing must match a name in `config/raw_produce.yml`.
Barcodes, volume packs and existing nutrients (including zero) exclude a food.

The food and portion APIs include `nutrition_estimate` with the source name and URL.
Diary entries retain an `estimated` flag even if the food later changes. To replace
estimates, clear all nutrients and save before entering a verified label.

Source: [Matvaretabellen 2026](https://www.matvaretabellen.no). Norwegian Food Safety Authority.
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The [English food records](https://www.matvaretabellen.no/en/api/)
were reduced to energy (kcal), fat, carbohydrate, protein and salt (g) per 100 g.
Lithuanian lookup names were added. Values are unchanged.

### Audit label units

Run `bin/rails catalog:audit_labels` for a read-only JSON Lines report. Redirect
stdout to a local file under `tmp/`. Optionally set `ITEM_ID` for one food,
`LABEL_FILE` for manufacturer rows, `OFF_PRODUCTS_JSONL` for a local regional
extract or `SHOPS=1` for live checks of linked retailer products. Shop checks
use the existing host limits and stop if a retailer blocks access.

The audit checks complete panels too. Each finding includes the saved unit,
pack dimensions, values, reasons and candidate sources. A missing conversion
means the ingredient has a volume label but lacks the measurements needed to
use grams. It does not prove that the label is wrong. Treat conflicting title
sizes as review clues. A 100 g label on an 85 ml bottle is valid. Rebuild old
regional extracts from the next available dump to include such labels.


### Read packaging photos locally

Install Node 24, ImageMagick and the scanner with `npm ci --prefix tools/label-scanner --ignore-scripts`.
Run `bin/rails catalog:scan_labels` for up to 20 public catalog photos, setting
`AFTER_ID` to the last item ID to continue and `LIMIT` to 1–200 to change batch size.
Use `ITEM_ID=123` to scan one product, optionally with `PHOTO_FILE` set to a local
package image. Local photos stay on this machine. Public downloads use the existing
retailer host restrictions and stop on access blocks. The scanner uses bundled
Lithuanian and English OCR data. Save stdout as UTF-8 JSON Lines under tmp.
Results are unverified. Missing values can mean the label is not visible or readable.
Check the actual pack and variant before accepting a barcode or nutrients.
Run scanner tests with `npm test --prefix tools/label-scanner`.


### Correct labels and review evidence

Run `bin/rails catalog:review_labels` for a JSON Lines preview with the audit
options and/or `PHOTO_RESULTS` from the local scanner. `APPLY=1` saves review
suggestions in Catalog → Review nutrition. It does not trust OCR or Open Food Facts
for automatic replacements. Invalid, partial and duplicate-code candidates stay
in the report for manual investigation. Keep evidence files private.

Only set `TRUSTED_LABEL_HOSTS` to a comma-separated list of exact manufacturer
hosts after verifying the origin and contents of your local `LABEL_FILE`.
The URL in that file is a declaration, not authentication. With `APPLY=1`, a
complete manufacturer label can replace an unchanged import only when its GTIN,
product and pack match, no conflicting evidence was found and the host is trusted.
Dismissed suggestions stay dismissed for the same food and evidence. Changes
affect future calculations. Saved diary snapshots retain their known values
and can [recover missing nutrition](#recover-missing-diary-nutrition).


### Recipe amounts

For each ingredient, send `grams`, `millilitres`, or a named serving. For example,
send `{"servings":4,"serving_name":"Slice","serving_grams":25}` to save four slices.
For a drink, send `{"servings":2,"serving_name":"Shot","serving_millilitres":25}`.
Include `item_id` when adding the ingredient. The API checks the name and amount
against the food, then returns `grams: 100` or `millilitres: 50` and a `measure` object
with the serving details. The count and total amount must each fit two decimal places.
Changing the food's serving size later preserves the recipe's saved amount. Switching back to
grams or millilitres clears the serving details.

Liquid amounts use the per-100 ml label directly. An ingredient's mass is only derivable when the same
pack has a known net weight and volume. Without a measured batch weight or a
complete conversion, `weight_grams` and `per_100g` are null. The whole batch still
has totals. Send `batch_fraction` (0.01–1, e.g. 0.5 for half) instead of grams to
log or price a share. For one-off changes use the saved `batch_version` and
`ingredient_millilitres` for volume, `ingredient_grams` for weight or `ingredient_servings`
for named measures, keyed by food ID. Zero omits a line for that meal only. Existing gram-based
ingredients remain in grams until their owner explicitly changes them.


### Import safeguards

A shop's per-kilo or per-litre comparison price describes the sale unit. Only
an explicit nutrition reference can set a label automatically. Rimi tables marked
`100 g/ml`, and Barbora and LastMile nutrition values without an explicit
per-100 reference, stay out of totals. The importer can still save the food,
pack and price. For foods with no label, check Catalog → Review nutrition,
compare the printed pack against the values and choose **Per 100 g** or
**Per 100 ml**. No unit is preselected. Dismiss evidence you cannot verify.

Use `catalog:audit_labels` for conflicting pack sizes and unresolved units.
`SHOPS=1` also reports ambiguous live tables without treating them as confirmed.
A refresh preserves manual and verified panels, including deliberately blank
values. A price refresh alone never updates nutrition.
