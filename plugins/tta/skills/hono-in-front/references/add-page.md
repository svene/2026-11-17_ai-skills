# Add a page or component

For a tta project with `ui=hono-in-front`. The work is in `inbound-http-json-vm` and is almost the same as with htmx + Hono: follow the htmx-hono skill's [add-page.md](../../htmx-hono/references/add-page.md), step by step, with the changes below. **`ui-hono` does not change**: its handlers, the Menu and the titles follow from the Page table. A step that seems to need code there is a sign that something belongs in Quarkus.

With `openapi=true`, read [openapi.md](openapi.md#a-new-page) first.

- **Step 3, names.** The Page URL is a plain path outside `/uiroute/` and `/assets/`. It may share its path with an Action. Put the constant first in `UiPage` only if the page becomes the Default page, to which `/` redirects; otherwise its place is its place in the Menu.
- **Step 6, writes.** No `@Produces(APPLICATION_JSON)` on an Action: the browser's `Accept: text/html` reaches it unchanged, and it would answer `406`. Copy a method of `ReservationActionReceiver`, not one of a JSON API Receiver.
- **Step 7, texts.** The Front server translates them. Dates are shown in its time zone (`TZ`), because a request does not say the user's.
- **Step 9, templates.** They run on the Front server, once per request:
  - nothing of the browser (`document`, `window`, `navigator`);
  - `t`, `formatNumber` and `formatDate` only inside the template function, never in a constant of the module: outside a request they throw;
  - never `raw()` on view model data: unescaped, it is an injection for every user.
- **Step 10, wire.** `routes.ts` and `api.ts` in `cross.htmlrender.app`. There is no shell in this module; `ui-hono/src/pages.ts` needs no edit.
- **Step 11, test.** `<X>UiTest` as described, against Quarkus. In it, send each Action once with `Accept: text/html`, as htmx does (with `openapi=true`: `text/html, application/problem+json`). There is no `PagesTest`: `ui-hono/test/server.test.ts` runs over every entry of the Page table. A template with logic worth a unit test gets a `node:test` in `ui-hono/test/`, which calls `useCatalogs(catalogs, () => ({language: "en", formatTag: "en"}))` first, with the `catalogs` of `test/catalogs.ts`.
- **Step 12, verify.** The conventions test is `HonoInFrontConventionsTest`. `tsc` runs in both modules: an error about the Page table shows in `ui-hono`.
