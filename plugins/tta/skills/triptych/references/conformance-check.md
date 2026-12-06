# Triptych conformance check

Find every deviation, fix only what the user approves, and never commit. The reference for the generated pieces is the reference render: what tta generates for this project's current Choices, `./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`, after `rm -rf target/tta/check` (tta refuses a non-empty directory; `target/` is git-ignored) (ignore its `.git`; it needs git `user.name` and `user.email`).

## 1. Make sure the rules run

`app-server` must hold `devsupport/TriptychArchitecture`, `TriptychArchitectureConfig`, `ArchitectureTest`, `QuarkusConventionsTest` and `src/test/resources/archunit.properties`. A missing one is a major finding; restore it from the reference render. The project owns these files: report any rule it has weakened or removed.

Done when surefire reports `ArchitectureTest` and `QuarkusConventionsTest` as run.

## 2. Collect findings

Run `./mvnw verify`, then walk the checklist. Every row is either a finding or confirmed clean.

| Check | Severity |
|---|---|
| `ArchitectureTest` failures, one finding per violation | major |
| `QuarkusConventionsTest` failures, one finding per module | major |
| `@Disabled` on an architecture test, or `archRule.failOnEmptyShould` not `true` | major |
| a Handler injecting or calling a Handler in a `feature` slice (a Handler in a `cross` slice is allowed) | major |
| a module that does not fit `core` / `inbound-<tech>` / `outbound-<tech>` / `app-server`, or one technology spread over two modules | major |
| `app-server` with main sources | major |
| a module (`core`, `inbound-*`, `outbound-*`) without `META-INF/beans.xml` | major |
| a Receiver or Service unit-tested by calling its methods, instead of a `@QuarkusTest` in `app-server` | minor |
| an `*API` or `*Port` interface, or a class whose suffix contradicts its role or module | minor |
| `jandex-maven-plugin` in a pom (stale-index risk after IDE rebuilds; `beans.xml` replaces it) | minor |
| the README's `## Architecture` section, or its links, removed | minor |

Done when every checklist row is marked either finding or clean.

## 3. Report and fix

Show the findings grouped by severity, each with a file reference and the fix. Ask which to fix. Apply the approved fixes, then run `./mvnw verify` again. Done when the approved fixes are applied and the build is green.
