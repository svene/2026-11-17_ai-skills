# Triptych conformance check

Find every deviation, fix only what the user approves, and never commit. The reference for the generated pieces is the reference render: what tta generates for this project's current Choices, `./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`, after `rm -rf target/tta/check` (tta refuses a non-empty directory; `target/` is git-ignored) (ignore its `.git`; it needs git `user.name` and `user.email`).

## 1. Make sure the rules run

`app-server` must hold `devsupport/TriptychArchitecture`, `TriptychArchitectureConfig`, `ArchitectureTest`, `QuarkusConventionsTest`, any other class of the reference render's `devsupport` that these use (`ExcludeExternalSurrogates`), and `src/test/resources/archunit.properties`. A missing one is a major finding; restore it from the reference render. The project owns these files: report any rule it has weakened or removed. Judge them against the reference render, which has the rules of the project's own tta version: a rule only a newer tta generates is not a finding.

Done when surefire reports `ArchitectureTest` and `QuarkusConventionsTest` as run.

## 2. Collect findings

Run `./mvnw verify`, then walk the checklist. Every row is either a finding or confirmed clean.

| Check | Severity |
|---|---|
| `ArchitectureTest` failures, one finding per violation | major |
| `QuarkusConventionsTest` failures, one finding per module | major |
| `@Disabled` on an architecture test, or `archRule.failOnEmptyShould` not `true` | major |
| a Handler injecting or calling a Handler in a `feature` slice (a Handler in a `cross` slice is allowed) | major |
| a module that does not fit `core` / `inbound-<tech>` / `outbound-<tech>` / `lib-<tech>` / `app-server`, or one technology spread over two modules. Not findings: the UI's `ui-hono` (or, with `jablona` before tta 2.4, `ui-browser`), and `external-*` and `e2e-*` modules, which are not part of the system | major |
| a [Library module](https://github.com/svene/2026-12-06_tta/blob/main/docs/adr/0007-library-modules.md) (`lib-<tech>`) with a class outside `cross`, with a Receiver, SPI, Handler or Service, or that uses an adapter module or an SPI. `ArchitectureTest`'s three `library_modules_*` rules check it; by hand when they are missing | major |
| a Library module that serves more than one technology, or that only one module uses | minor |
| a cross slice that uses a feature slice, or slices that form a cycle. `ArchitectureTest` checks both; by hand when its `TriptychArchitecture` lacks the rules | major |
| `app-server` with main sources other than `cross.problem.GlobalProblemMappers` | major |
| a Java module (`core`, `inbound-*`, `outbound-*`, `lib-*`) without `META-INF/beans.xml` | major |
| a Receiver or Service unit-tested by calling its methods, instead of a `@QuarkusTest` in `app-server` | minor |
| an `*API` or `*Port` interface, or a class whose suffix contradicts its role or module | minor |
| `jandex-maven-plugin` in a pom (stale-index risk after IDE rebuilds; `beans.xml` replaces it) | minor |
| the README's `## Architecture` section, or its links, removed | minor |
| with `openapi=true`: a feature's Contracts not generated into the slice of the Receiver that implements them, by one generator execution per feature ([ADR 0008](https://github.com/svene/2026-12-06_tta/blob/main/docs/adr/0008-contracts-in-their-feature-slice.md)), unless the reference render does it the same way | minor |
| the project's own copy of `ProblemDetail`, `ProblemType` or `ProblemResponse` where the reference render takes them from `tta-http`; or a Business-rule problem that is not a constant of the module's `ProblemType` enum in `cross.problem` | minor |
| a JSON API Receiver that builds its own 400 or 409, or its own `application/problem+json` body, instead of calling `ProblemResponse` ([errors are problem details](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/http-jsonapi/README.md#errors-are-problem-details)). `ArchitectureTest`'s `json_api_answers_errors_through_problem_response` finds `Response.Status.BAD_REQUEST` or `CONFLICT`, `BadRequestException` and `application/problem+json` outside `ProblemResponse`; check a literal `status(400)` or `status(409)` by hand, and the whole row when the rule is missing (projects from tta before 0.9) | minor |
| a JSON API Receiver class with a `@POST`/`@PUT`/`@PATCH` method taking a body (a parameter without a JAX-RS annotation; with OpenAPI the annotations are on its Contract) that lacks the two unreadable-body `@ServerExceptionMapper` methods, for `MismatchedInputException` and `WebApplicationException` ([a body that cannot be read](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/http-jsonapi/validation.md#both-a-body-that-cannot-be-read)). `ArchitectureTest`'s `json_api_receivers_map_unreadable_bodies` checks it; by hand when the rule is missing (projects from tta before 0.9) | major |

Done when every checklist row is marked either finding or clean.

## 3. Report and fix

Show the findings grouped by severity, each with a file reference and the fix. Ask which to fix. Apply the approved fixes, then run `./mvnw verify` again. Done when the approved fixes are applied and the build is green.
