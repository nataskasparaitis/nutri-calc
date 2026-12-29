# Design decisions

White surfaces, DM Sans with Lithuanian characters, a four-pixel spacing scale, 44 px controls, violet focus outlines and a green navigation accent. [Green labels can bias perceived healthfulness](https://pubmed.ncbi.nlm.nih.gov/23444895/), so green identifies actions and selected navigation, never a food rating. [Research on color associations](https://pubmed.ncbi.nlm.nih.gov/39806242/) links white, green and blue to calmer feelings and yellow and orange to energetic ones. Use citrus, blue and berry accents sparingly. Nutrient colors are design choices. Always pair them with text and units. Red indicates destructive actions and errors. Test to [WCAG 2.2 AA](https://www.w3.org/TR/WCAG22/).

| Screen      | Phone                                                      | Desktop                                         |
| ----------- | ---------------------------------------------------------- | ----------------------------------------------- |
| Diary       | Date, daily summary then meal rows above bottom navigation | Daily summary beside meal groups                |
| Food picker | Search, touch rows, separate detail view                   | Constrained search column with a clear way back |
| Portion     | Stacked fields, preview, save in document flow             | Centered editor, related inputs side by side    |

Only expose sections as their routes become functional. Keep sensitive form data out of browser storage.

[Vilnius University research](https://journals.vu.lt/psichologija/en/article/download/34682/33640) also found frequent associations between yellow and joy among Lithuanian respondents. The interface uses warm yellow for the breakfast and energy illustrations. Color association research does not establish a universal palette for specific macronutrients.

## Finding a food and recording a portion

**A typical repeat visit starts with a known product.** A [mixed methods nutrition app study](https://mhealth.jmir.org/2023/1/e39515) included a 1,420-person survey. Navigation and database reliability ranked highly. Time was the leading reason for stopping among the 38 respondents who answered that question. In a separate [four-day food diary study](https://pubmed.ncbi.nlm.nih.gov/30184514/), 80% of 43 participants rated the app easy to use, yet only 20% intended to continue. Matching products, estimating portions and time spent entering food were sticking points. These studies identify useful problems to test. They do not measure NutriCalc's retention.

| Task                     | Design decision                                                                                                                                               | What to check                                                                                                              |
| ------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------- |
| Identify a package       | Show the full photo, name and known pack size. Keep the text when a photo fails. Keep reference values explicitly per 100 g or 100 ml.                        | Select between two similar packages with different volumes. Repeat with images disabled.                                   |
| Find something familiar  | Keep the current list and category when typing. Search the entire list before paginating. Offer an explicit way to widen empty results with the query intact. | A saved food from a later page is searchable. A matching unsaved item stays outside Favorites.                             |
| Inspect before recording | Visitors can read a label before signing in. The first action opens the portion fields. Only **Save to diary** writes an entry.                               | Read a label without creating a diary entry, then sign in and log a portion.                                               |
| Fix a mistake            | A row opens its source. Pencil edits the recorded amount. The bin asks for confirmation. Show both actions on touch and keyboard focus.                       | Change a portion without changing the saved food or recipe. Cancel a removal. Move a diary row without following its link. |
| Build a recipe           | The picker opens the same food with a prominent ingredient action. An explicit return restores the filter. Keep the URL and copy control separate.            | Check a product, return to the search, add it and share the recipe at 320 px.                                              |

### Why these choices

- [Research on food journaling barriers](https://pubmed.ncbi.nlm.nih.gov/26894233/) identifies entry problems and demotivating feedback. Keep recovery low-cost. Avoid guilt messages, forced streaks or making saving a favorite feel like a commitment.
- [Dietary assessment researchers](https://pmc.ncbi.nlm.nih.gov/articles/PMC8803491/) identify favorites, recent items and copying as opportunities to save time. Keeping the same search terms and meal avoids asking people to reconstruct their intent.
- [Recognition over recall](https://media.nngroup.com/media/articles/attachments/Heuristic_6_compressed.pdf) supports familiar photos and visible labels. [Baymard's thumbnail research](https://baymard.com/research-articles/secondary-hover-information) concerns retail browsing. Using package imagery for food recognition is an application of that finding. The best photo size for a compact diary still needs user testing.
- [Progressive disclosure](https://www.nngroup.com/articles/progressive-disclosure/) informed the separation between inspection and editing. Logging is a frequent task here, so the extra tap is a real tradeoff. Keep the action obvious beside the label and measure whether repeat logging becomes slower.
- [Consistent identification](https://www.w3.org/WAI/WCAG22/Understanding/consistent-identification.html), [visible focus](https://www.w3.org/WAI/WCAG21/Understanding/focus-visible) and [target spacing](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html) guide the shared row actions. The project uses 44 px targets. Check keyboard, touch and mouse independently.

### What to measure next

Start with short, observed tasks on a phone and desktop. Ask participants to find a familiar product, compare similar packs, log a half portion, correct it and reuse it in a recipe. Record task completion, time, wrong-package selections, backtracking and whether they can explain the reference unit. Include new users and people who log most days.

For a larger opt-in trial, compare the share of first-time loggers who log again on another day in the following week, and again in week four. Compare task time and immediate corrections alongside return rates. Separate first-time and repeat use. A quick successful lookup is valuable even if the visitor never signs up. Avoid collecting raw searches, food names, meal contents or image URLs. No analytics were added for this change.

### Consistency review across the app

I traced the routes from sign-in, a diary day, recipe collections, a shared recipe, a shopping list and the price comparison pages. The most consequential mismatch was that looking up a food could put the user into a form for changing a diary entry. Viewing now opens the product, and editing stays on the pencil. The same distinction applies to recipe ingredients. Search, including the smaller pickers, uses one set of collection rules.

**Keep these differences intentional.** A grocery line is a purchase checklist. Its large tap target should still check the item off. A linked product is a separate control. Price comparison needs store terms next to the product. Catalog review needs two packages side by side. Tall standalone photos in every row would push the information needed for those decisions off a phone screen. Product pages use the largest image. Rows and amount forms use smaller, uncropped versions.

**Findings at the time of the food discovery review** are listed below. The first four describe the original behavior. See the follow-up work on [recipe ranking](https://github.com/nataskasparaitis/nutri-calc/issues/601), [food pagination](https://github.com/nataskasparaitis/nutri-calc/issues/602), [store navigation](https://github.com/nataskasparaitis/nutri-calc/issues/603) and [live recipe search](https://github.com/nataskasparaitis/nutri-calc/issues/604) for current status.

1. **Keep a popular recipe still when saving it.** [RecipeFavorite](src/recipes/RecipeFavorite.tsx) refreshes the ranked list immediately. A count change can move a recipe across a page boundary. The [existing test](tests/popular.spec.ts) changes the count but keeps the same rank. Test a promotion from position 21 to 20 and keep the heart available for a second tap, as on Foods.
2. **Recover from an empty last page.** The [Favorites test](tests/favorites.spec.ts) saves 21 foods, removes the only one on page two and expects “Page unavailable.” For a removal made in this tab, try returning to the last remaining page with the search and category intact. Still distinguish a stale link opened from elsewhere.
3. **Restore context after a store detour.** The [gallery shortcut](src/foods/SearchList.tsx) and [Back to foods](src/prices/Preferences.tsx) preserve the diary date and meal but drop the search, category, list and page. Compare that with opening Prices from a specific food, which keeps the food URL. Test returning from Stores & offers to page two of a filtered list. Keep the return location in navigation state to avoid mixing store and food filters.
4. **Make simple search feel consistent.** [Collection search](src/recipes/RecipeSearch.tsx) waits for submission. Foods responds as people type. Test live results in My collection and Favorites while keeping an explicit Apply action for multi-field nutrient filters. Watch for users retyping a query while stale results are still visible.
5. **Make recovery from gaps easy.** [Progress](src/progress/History.tsx) already distinguishes missing days from partial values, and goals are optional. Keep this distinction. Test returning to the diary after a week away without asking for missed days to be filled in.

[Food journal research](https://pmc.ncbi.nlm.nih.gov/articles/PMC4755274/) describes users feeling judged and changing what they recorded. [A longitudinal habit study](https://doi.org/10.1002/ejsp.674) found that repeating a behavior in a familiar context can make it more automatic, with considerable variation between people. A practical hypothesis for NutriCalc is that returning to a familiar meal, finding a saved food and easily correcting its portion will help people return voluntarily. Measure that directly before adding reminders or rewards.
