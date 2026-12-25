# Add a page or component

For a tta project with `ui=jablona`. The work is all in `inbound-http-json-vm`, and its steps are those of the htmx-hono skill's [add-page.md](../../htmx-hono/references/add-page.md): follow it step by step, with the changes below. `cross.htmlrender.infra` and the scripts in `assets/js/` do not change; a step that seems to need code there is a sign that something belongs in the feature slice.

With `openapi=true`, read [openapi.md](openapi.md#a-new-page) first.

- **Step 3, names.** The page's constant takes its title as a method of `Msg`: `<X>("/<x>", Msg::<x>PageTitle, PageRoute.of(UiRouteName.<X>Page))`. The Page URL is a plain path outside `/uiroute/`, `/uipage/`, `/ui-events`, `/assets/` and `/api/`. Put the constant first only if the page becomes the default page.
- **Step 4, view models.** The same URL answers the view model as JSON to whoever may open the page: leave out what they may not see. A page of parts from several slices names several routes in its `PageRoute.of(…)` list, or its template loads the other slice's part by name (step 9).
- **Step 5, reads.** The `<X>UiReceiver` pairs each route with its view model and its template:
  ```java
  return Map.of(
  	UiRouteName.<X>Page, new UiComponent<>(_ -> page(), <X>Page::render),
  	UiRouteName.<X>Row, new UiComponent<>(query -> row(id(query.getFirst("id"))), <X>Row::render));
  ```
- **Step 6, writes.** No `@Produces(APPLICATION_JSON)` on an Action: htmx's `Accept: text/html` would get a `406`. Copy a method of `ReservationActionReceiver`, not one of a JSON API Receiver.
- **Step 7, texts.** The files are `src/main/resources/messages/<tag>.json`. The code `<x>.form.submit` becomes `Msg.<x>FormSubmit()`; each parameter has a type, `Msg.<x>Line(Msg.item(…), Msg.quantity(…))`. A new language is one more file, and its entry in `quarkus.live-reload.watched-resources`.
- **Step 8, generate.** `./mvnw -q -pl inbound-http-json-vm -am compile` writes `Msg` and the templates' classes; there are no TypeScript types. A running dev mode needs a restart for a new template, class or code.
- **Step 9, templates.** One `<Route>.jablona` per route, next to its `<Route>VM`:
  ```java
  final class <X>List {

  static Html render(<X>ListVM vm) { return html`
  	<div
  		id="<x>-list"
  		hx-get="${UiRouteName.<X>List.url()}"
  		hx-trigger="${<X>Saved} from:body, ${ChannelOpened} from:body"
  		hx-swap="outerMorph"
  		hx-sync="this:queue last"
  	>
  		${vm.items().isEmpty()
  			? html`<p>${Msg.<x>ListEmpty()}</p>`
  			: html`<ul>${each(vm.items(), item -> html`<li>${item.name()}</li>`)}</ul>`}
  	</div>
  `; }
  }
  ```
  - Import `UiEventName.*`, `ActionUrl.actionUrl`, `FieldAttributes.attrs`, `Html.each` and `Texts.formatNumber` or `formatDate` statically, as tta's templates do. `html` needs no import.
  - A form: `<form hx-post="${actionUrl(<X>ActionReceiver.class, "save")}" hx-swap="none">`, path parameters after the method's name. Its inputs stand in the form's own template, named exactly as the Action's `@FormParam`s, with `${attrs(vm.constraints().get("name"))}`; with validation, `vm.messages().get("name")` as the second argument.
  - A link to a page is `<a href="${UiPage.<X>.path()}">`.
  - A component of the same slice is a call, `${<X>List.render(vm.list())}`. One of another slice loads itself: `<div hx-get="${UiRouteName.<Y>List.url()}" hx-trigger="load" hx-swap="outerHTML"></div>`.
  - Nothing but the view model: no Handler, no CDI, no clock. More than a choice or a loop goes into a Java method, a sentence used twice into `<X>Texts`.
- **Step 10, wire.** Nothing: no `routes.ts`, no `api.ts`, no shell.
- **Step 11, test.** `<X>UiTest` as described; it asks for no HTML, so it gets the JSON. Add for the HTML, because a template that throws shows only when it runs:
  - each route once per state of its view model (empty and filled), and the Page URL, with `Accept: text/html`, expecting 200 and a word of the page;
  - each Action once with `Accept: text/html` (with `openapi=true`: `text/html, application/problem+json`).

  There is no `PagesTest`. A template with logic worth a unit test is called inside a language: `Texts.in(Msg.LANGUAGES.choose("en", null), () -> <X>List.render(vm))`.
- **Step 12, verify.** The conventions test is `JablonaConventionsTest`. Line N of a template error is line N of the `.jablona` file.
