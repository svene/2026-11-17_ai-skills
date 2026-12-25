# Hono behind conformance check

For a tta project with `ui=hono-behind` (before tta 2.0: `hono-behind=true`). Find every deviation, fix only what the user approves, and never commit. The reference for every comparison below is the reference render: what tta generates for this project's current Choices, `./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`, after `rm -rf target/tta/check` (tta refuses a non-empty directory; `target/` is git-ignored) (ignore its `.git`; it needs git `user.name` and `user.email`).

## 1. Build

Run `./mvnw verify`. A red `tsc`, `server.test.ts`, `HtmlRenderTest` or `*UiTest` is a finding in itself; read its errors before walking the checklist. Done when the build result is recorded.

A green build says little about production: the deployment, the proxy settings and `SIGTERM` are in no test (row 26), nor is `@Produces` on most Actions (row 5) or the push channel's browser code (row 22).

## 2. Collect findings

Walk the checklist over `inbound-http-json-vm`, `ui-hono` (`src/`, `browser/`, `test/`, `scripts/`, the pom and the `Dockerfile`), `application.properties`, `kubernetes/` and the user's own deployment files. The checklist is the table in step 4 of [SKILL.md](../SKILL.md) (27 rows; with `openapi=true`, some read as in [openapi.md](openapi.md#the-checklist)), and its output is the same filled-in table; fix nothing yet, step 3 asks first. A row marked in the table's Build column gets its verdict from that build: `build` when the test passed, a finding when it failed or is `@Disabled`.

`diff -r -x node_modules -x node -x dist ui-hono target/tta/check/ui-hono` finds most of what rows 9, 12, 18 to 20 and 25 ask for: every difference is a change by the user, which is a finding or on purpose. Do the same for `cross/htmlrender/infra` (rows 13 to 15, 22 and 24), `application.properties` and `kubernetes/`. The templates, Receivers and view models of the feature slices have to be read, each one: rows 5, 7, 8, 11 (before tta 2.3), 16, 21 and 23.

Done when every checklist row is marked either finding or clean, or `build`; each finding names its file and line.

## 3. Report and fix

Show the findings grouped by severity, each with a file reference and the fix. Ask which to fix.

- In `ui-hono` and `cross.htmlrender.infra`, the fix is the generated version of that piece. Code for one page or a rule of the business moves to the feature slice.
- What a template or the Render server fetches by itself moves into the view model, built in the `*UiReceiver`.
- For a missing `no-store` that the project's tta version does not generate yet, the fix is the code in [Server push with htmx](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/server-push/htmx.md#one-channel-per-tab).
- For a mismatched verb, the Java annotation is the source of truth unless the user says otherwise.
- `proxy-address-forwarding` without `trusted-proxies`: only the user knows the Ingress's address. If you can't ask, remove the proxy settings from `application.properties`, leave them as the comment in `kubernetes/deployment.yaml` that tta generates, and say that the address is missing. Never invent one.
- An access rule is the user's decision: propose it, and say who can read the data today.
- A deployment file of the user's: propose the change, and say what breaks without it.

Apply the approved fixes, then run `./mvnw verify` again. Done when the approved fixes are applied and the build is green.
