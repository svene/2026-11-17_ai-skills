# Hono in front conformance check

For a tta project with `ui=hono-in-front` (before tta 2.0: `hono-in-front=true`). Find every deviation, fix only what the user approves, and never commit. The reference for every comparison below is the reference render: what tta generates for this project's current Choices, `./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`, after `rm -rf target/tta/check` (tta refuses a non-empty directory; `target/` is git-ignored) (ignore its `.git`; it needs git `user.name` and `user.email`).

## 1. Build

Run `./mvnw verify`. A red `tsc`, `server.test.ts` or `*UiTest` is a finding in itself; read its errors before walking the checklist. Done when the build result is recorded.

A green build says little about production: the `%prod` settings, the probes, `SIGTERM` and the browser's `Accept` header are in no test (rows 5, 13 and 24).

## 2. Collect findings

Walk the checklist over `inbound-http-json-vm`, `ui-hono` (`src/`, `browser/`, `test/`, `scripts/`, the pom and the `Dockerfile`), `application.properties`, `kubernetes/` and the user's own deployment files. The checklist is the table in step 4 of [SKILL.md](../SKILL.md) (25 rows; with `openapi=true`, some read as in [openapi.md](openapi.md#the-checklist)), and its output is the same filled-in table; fix nothing yet, step 3 asks first. A row marked in the table's Build column gets its verdict from that build: `build` when the test passed, a finding when it failed or is `@Disabled`.

`diff -r -x node_modules -x node -x dist ui-hono target/tta/check/ui-hono` finds most of what rows 8 to 18 ask for: every difference is a change by the user, which is a finding or on purpose. Do the same for `cross/htmlrender/infra` and `application.properties`. The templates and Receivers of the feature slices have to be read.

Done when every checklist row is marked either finding or clean, or `build`; each finding names its file and line.

## 3. Report and fix

Show the findings grouped by severity, each with a file reference and the fix. Ask which to fix.

- In `ui-hono`, the fix is the generated version of that piece. Code for one page or a rule of the business moves to Quarkus.
- For a row 13 or 20 finding the project's tta version does not generate yet, the fix is the code in [Hono in front of Quarkus](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/hono-quarkus/README.md#quarkus) or [Server push with htmx](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/server-push/htmx.md).
- For a mismatched verb, the Java annotation is the source of truth unless the user says otherwise.
- A deployment file of the user's: propose the change, and say what breaks without it. Whether a cluster's address range is narrow enough for `TRUSTED_PROXIES` only the user can tell.

Apply the approved fixes, then run `./mvnw verify` again. Done when the approved fixes are applied and the build is green.
