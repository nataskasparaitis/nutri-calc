# Diary performance

Use Node 24, the production build and the browser setup in README. Run `npm run build` then `npm run lab`. Two Chromium workers use Playwright's emulated desktop (1440 × 940, normal CPU, 30 ms, 10 Mbps down) and phone (390 × 844, 4× CPU slowdown, 120 ms, 1.6 Mbps down), both at 0.8 Mbps up on Windows. The loopback server uses 103 synthetic products, a day with 125 entries, an empty day and a 20-row page size. No personal records are sent to a metrics service.

Use the [Core Web Vitals](https://web.dev/articles/vitals) field goals at the 75th percentile separately on mobile and desktop. LCP ≤ 2.5 seconds, INP ≤ 200 ms and CLS ≤ 0.1. No field data is available. The lab records cold-cache Largest Contentful Paint, accumulated unexpected layout shifts during the short observation window, time to visible content and total requests. Return navigation measures elapsed time including automation and rendering. This is a responsiveness proxy. Real INP needs field measurements.

## Three-run medians

Before is commit 7261e7a. After reserves space for the pending summary and splits out account access, catalog management and the entry editor. Values show before → after. Each cold visit starts signed in, clears the HTTP cache and waits for the relevant content.

| Device and task      |    LCP (ms) |  Layout shift | Content visible (ms) | Requests |
| -------------------- | ----------: | ------------: | -------------------: | -------: |
| Phone diary          | 1240 → 1232 |   .164 → .002 |          1612 → 1885 |    7 → 7 |
| Phone long history   | 1368 → 1544 |   .149 → .015 |          1935 → 1929 |    8 → 8 |
| Phone picker         | 1480 → 1500 |         0 → 0 |          1874 → 1949 |    8 → 8 |
| Phone portion        | 1340 → 1476 |     <.001 → 0 |          1461 → 1531 |    7 → 7 |
| Desktop diary        |   300 → 300 | <.001 → <.001 |            452 → 437 |    7 → 7 |
| Desktop long history |   300 → 296 | <.001 → <.001 |            457 → 455 |    8 → 8 |
| Desktop picker       |   368 → 380 |         0 → 0 |            436 → 463 |    8 → 8 |
| Desktop portion      |   384 → 360 |         0 → 0 |            461 → 448 |    7 → 7 |

Returning to the previous day took 83 → 74 ms on phone and 56 → 69 ms on desktop. The observation window counted 0 → 0 requests on phone and 2 → 2 on desktop, including any requests still starting for the intervening day. Rapidly typing five letters took 919 → 935 ms on phone and 861 → 841 ms on desktop until the filtered row was visible. Each search issued one request including the debounce and network wait.

The clearest improvement is phone layout stability. Some cold content times increased, especially on the phone. All median LCP values remained below 2.5 seconds. An intermediate build that preloaded the font measured 1412 ms phone diary LCP, so the final build lets CSS request the font. Local CPU contention affects elapsed times. Compare repeated samples before changing budgets.

Initial diary JavaScript went from 118.24 to 116.93 KiB with Node gzip. The build traverses the static imports of the Vite entry once, reports their combined compressed size and fails above 200 KiB. A unit test checks a one-byte overrun. Keep future camera and chart libraries in lazy routes. Reserve image dimensions and continue paginating large lists.
