# Writing specs

One spec per page or flow in `e2e-playwright/tests/`, named after it (`customer.spec.ts`). tta's `tests/reservation.spec.ts` is the worked example, and `order.spec.ts` for a second page that sees a change; if the user changed or deleted it, its copy is in the reference render (`./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`, after `rm -rf target/tta/check` (tta refuses a non-empty directory; `target/` is git-ignored)). Follow its shape; don't write specs from memory.

The rules behind these patterns, and why, are defined in the tta repo: [docs/techniques/e2e-testing/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/e2e-testing/README.md) (specs and the htmx rules) and [docs/techniques/e2e-testing/quarkus.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/e2e-testing/quarkus.md) (the two server modes, the config, seed data).

## Add a spec

1. **Pick the page or flow** with the user, and read its feature slice: the Page URL, the Receiver behind each URL, the data it shows, what a write changes, the UI events it listens to. `PlaywrightConventionsTest` wants `tests/<slice>.spec.ts` for every feature slice with a page.
2. **Write the spec** following the rules below. Seed data the app does not create on start comes through the app's own API or UI in the test itself.
3. **Run it** in `e2e-playwright/`: `npm test -- tests/<name>.spec.ts`, then the whole suite with `npm test`. Done when both are green, and the spec goes red when the behaviour it checks is broken (break it once by hand, then restore it).

## Rules

- **Locators by role:** `getByRole`, `getByLabel`, `getByText`, as the user perceives the page. A CSS or id selector is for elements without a role, like `#error-banner`. The names are the English texts of the Message catalog (`en.json`), and the config's `locale: "en-US"` makes the browser ask for them. A new language gets no spec: `language.spec.ts` covers one translated language for all.
- **Web-first assertions:** `await expect(locator).toBeVisible()`, `toHaveText`, `toHaveCount` retry until they pass. An effect that arrives later than the next render (a Kafka consumer, a scheduled job, an outbound call) gets `expect.poll(() => …, {timeout: 15_000})`, and the test timeout stays above that wait.
- **Data that survives a rerun:** the jar mode starts with fresh seed data, but tests within one run share it, and a reused dev server keeps it across runs. A test that creates data names it uniquely (`` `Ada ${Date.now()}` ``) and asserts only on its own rows. Seed data that tests rely on is deterministic (a fixed seed, fixed rows).
- **A small fixed resource every test needs**, such as the five tables: the suite runs with `workers: 1`, and each test that uses it first frees it through the UI (`test.beforeEach` with `freeAllTables(page)`). Leave `workers: 1` in place while any spec does this. A request for 7 persons fits no table, so a test that only needs a request uses it and seats nobody.
- **Background jobs off:** anything that changes data on its own (schedulers, simulators, auto-replenishment) is switched off with `-D` flags in `appFlags` in `playwright.config.ts`, each with a comment saying why.
- **No retries, no sleeps:** `retries` stays 0 and `waitForTimeout` stays out. A flaky test waits for the wrong thing; find the event it should wait for.

## htmx

An htmx page answers an action with requests the test cannot see in the DOM until they land:

- **Pair the wait with the action:** `await Promise.all([page.waitForResponse(match), button.click()])`. A `waitForResponse` started after the click can miss a fast response.
- **Anchored route matches:** `new RegExp(`/uiroute/${name}(\\?|$)`)`, so `ReservationList` does not also match `ReservationListItem`.
- **Open a page by its Page URL** (`/restaurant`, never `/uiroute/…`), and wait for its heading, as `openRestaurant` in `restaurant.ts` does. With htmx-hono the URL answers an empty shell, so `goto` returns before the page arrives. `openPage` follows the Menu link: a boosted navigation, without a document load.
- **Assert absence after the request:** "nothing was swapped" is meaningful only once the response has arrived. Wait for it (with `r.status() === 500` for a failure path), then assert `toHaveCount(0)`.
- **Failure paths with `page.route`:** `route.fulfill({status: 500, …})` on the component route tests the 5xx banner without breaking the app.

## Push channel

Every page opens `GET /ui-events` once, and its components fetch again on the UI events they list ([Server push with htmx: Testing](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/server-push/htmx.md#testing)). `push-channel.spec.ts` covers the channel itself; a feature's spec covers its own events:

- **A second page sees the change:** open another page with `context.newPage()`, act on the first, and expect the change on the second without a reload. Close the page in `finally`.
- **Pending turns finished:** expect the waiting row, then the finished one with a long timeout (`DECIDED`), without a reload in between.
- **Typed text survives:** type into a form on one page, cause a re-fetch from the other, and expect the text to stay.
- **A list can fetch at any moment:** the lists also fetch when the channel opens (`ChannelOpened`). A test that counts requests, or answers one with `page.route`, uses a route nothing else triggers, such as the page's own.
- **`setOffline` does not close an open stream.** To play an outage, remove the channel's element and put it back, or block `**/ui-events` before the page loads.
- **Counting streams** waits about 2 s first, in `page.evaluate`: absence can't be awaited. That is the only reason for a fixed wait.
