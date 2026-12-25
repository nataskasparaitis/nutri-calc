# Accessibility checks for the responsive site

The current flow targets [WCAG 2.2 AA](https://www.w3.org/TR/WCAG22/). Automated checks cover part of that standard. All local browser runs use the production build and synthetic records.

| Browser or environment                    | Size and input                                                                       | Result  |
| ----------------------------------------- | ------------------------------------------------------------------------------------ | ------- |
| Windows Chromium, desktop                 | 1440 × 940, keyboard only from sign-in through logging                               | Passed  |
| Windows Chromium, emulated phone          | 390 × 844, touch emulation and keyboard-only path                                    | Passed  |
| Chromium reflow                           | 320, 390, 768, 1024 and 1440 CSS pixels in tall and wide windows                     | Passed  |
| Chromium enlarged text and reduced motion | 720 × 450 equivalent to a 1440 × 900 viewport at 200% zoom, plus 200% root text size | Passed  |
| Chromium, compact viewport                | 320 × 350 with a focused field and a long Lithuanian product name                    | Passed  |
| Real iOS Safari and VoiceOver             | Dynamic Type, software keyboard, portrait and landscape, safe area and one hand      | Pending |
| Real Android Chrome and TalkBack          | System text size, software keyboard, rotation and touch                              | Pending |
| Desktop with screen reader                | Native zoom, NVDA or VoiceOver, browser and OS keyboard interaction                  | Pending |

Playwright tests the main flows with keyboard input and checks dialog Escape and return focus. Geometry assertions catch column overlap, undersized primary actions and horizontal overflow. Axe checks signed-out, empty, loaded, picker, portion, confirmation and error states. The calorie ring and colored nutrient dots have adjacent textual equivalents. Use `npm run browser` to repeat the checks. The browser suite has no access to personal accounts.

On hardware, sign in, switch days, add a portion using a decimal comma, edit the portion, cancel deletion with Escape or the platform equivalent, then confirm removal and sign out. Verify reading order, announcements, focus, keyboard clearance and touch targets. Record the device, OS and browser version in #151 before closing it. Recheck all failures after changes. Repeat this matrix for future screens.

## Expanded release checks

The extended Playwright matrix covers Progress, Account, Grocery lists, Popular recipes, Stores & offers, Import preview, Price checks and Create food. Each route is audited with axe and checked for overflow in portrait and landscape. The chart test checks column geometry, keyboard selection and the equivalent daily table. Labels include the date shown in each bar. The enlarged navigation can wrap and leaves space for keyboard focus.

| Browser                           | CSS widths                | Input and state                                     | Result   |
| --------------------------------- | ------------------------- | --------------------------------------------------- | -------- |
| Windows Chromium                  | 320, 390, 768, 1024, 1440 | Keyboard, reduced motion, populated chart and forms | Passed   |
| Windows Chromium, phone emulation | 320, 390, 768             | Touch layout, keyboard, 200% root text at 720 × 450 | Passed   |
| Mobile WebKit, emulated           | 320                       | Enlarged store settings screenshot                  | Reviewed |

These runs use isolated records. Native screen reader, system text size, browser zoom and real touch results remain pending in the hardware rows above. Include a grocery comment, a store comparison, an import preview and the chart table when repeating the walkthrough.
