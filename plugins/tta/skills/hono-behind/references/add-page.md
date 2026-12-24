# Add a page or component

For a tta project with `ui=hono-behind`. The work is in `inbound-http-json-vm` and is almost the same as with htmx + Hono: follow the htmx-hono skill's [add-page.md](../../htmx-hono/references/add-page.md), step by step, with the changes below. **`ui-hono` and `cross.htmlrender.infra` do not change**: the shell, the Menu, the titles and the filter follow from the Page table. A step that seems to need code there is a sign that something belongs in the feature slice.

With `openapi=true`, read [openapi.md](openapi.md#a-new-page) first.

- **Step 3, names.** The Page URL is a plain path outside `/uiroute/`, `/uipage/`, `/ui-events`, `/assets/` and `/api/`; `PageTableCheck` fails the boot otherwise. It may share its path with an Action. Put the constant first in `UiPage` only if the page becomes the default page, to which `/` redirects; otherwise its place is its place in the Menu.
- **Step 4, view models.** The same URL answers the view model as JSON to whoever may open the page: leave out what they may not see. A page of parts from several slices names several routes in its `PageRoute.of(…)` list, or its template loads the other slice's part by name (step 9).
- **Step 6, writes.** No `@Produces(APPLICATION_JSON)` on an Action: htmx's `Accept: text/html` would get a `406`. Copy a method of `ReservationActionReceiver`, not one of a JSON API Receiver.
- **Step 7, texts.** The Render server translates them. Dates are shown in its time zone (`TZ`), because a request does not say the user's.
- **Step 9, templates.** They run on the Render server, once per request:
  - nothing of the browser (`document`, `window`, `navigator`), and nothing but the view model: no `fetch`, no file, no clock;
  - `t`, `formatNumber` and `formatDate` only inside the template function, never in a constant of the module: outside a request they throw;
  - never `raw()` on view model data: unescaped, it is an injection for every user;
  - a part of another slice loads itself: `<div hx-get="${nameUrl("<Y>List")}" hx-trigger="load" hx-swap="outerHTML"></div>`, without an import from that slice.
- **Step 10, wire.** `routes.ts` and `api.ts` in `cross.htmlrender.app`. There is no shell in this module; `ui-hono/src/pages.ts` needs no edit.
- **Step 11, test.** `<X>UiTest` as described; it asks for no HTML, so it gets the JSON, and needs no Render server. Add the Page URL, as its page envelope (`page` and `parts[0].route`), and send each Action once with `Accept: text/html`, as htmx does (with `openapi=true`: `text/html, application/problem+json`). There is no `PagesTest`. In the Quarkus tests a stub stands for the Render server, so the HTML of a template shows only in `ui-hono`: a template with logic worth a unit test gets a `node:test` in `ui-hono/test/`, which calls `useCatalogs(catalogs, () => ({language: "en", formatTag: "en"}))` first, with the `catalogs` of `test/catalogs.ts`.
- **Step 12, verify.** The conventions test is `HonoBehindConventionsTest`. `tsc` runs in both modules: an error about the Page table shows in `ui-hono`. Then open the page once with both servers running: a template that throws is a `500` that no test finds.

If the project has access rules, ask who may open the page, and put the same rule on its component routes `/uiroute/<Route>`, which answer the same data.
