# Triptych conformance check

For a project that already uses the Triptych architecture. Find every deviation, fix only what the user approves, and never commit.

## 1. Make the rules present

If `app-server` lacks any of the four devsupport classes or `archunit.properties`, run `${CLAUDE_SKILL_DIR}/scripts/add-rules.sh <dir> --package <root>`. Add the missing pom entries from `${CLAUDE_SKILL_DIR}/templates/fragments/` (ArchUnit and its version), and `src/main/resources/META-INF/beans.xml` (template `templates/fragments/beans.xml`) in every module except `app-server` that lacks it. If the parent pom still has `jandex-maven-plugin`, remove it once every module has its `beans.xml`. Existing rule files stay as they are: the project owns them. Compare them with the templates and report any rule the project has weakened or removed.

Done when `ArchitectureTest` and `QuarkusConventionsTest` exist and run: surefire reports both methods of `ArchitectureTest`.

## 2. Collect findings

Run `./mvnw verify`, then walk the checklist. Every item is either a finding or confirmed clean.

| Check | Severity |
|---|---|
| `ArchitectureTest` failures, one finding per violation | major |
| `QuarkusConventionsTest` failures, one finding per module | major |
| `@Disabled` on an architecture test | major |
| a Handler injecting or calling another Handler | major |
| a module that does not fit `core` / `inbound-<tech>` / `outbound-<tech>` / `app-server`, or one technology spread over two modules | major |
| `app-server` with main sources | major |
| an `*API` or `*Port` interface, or a class whose suffix contradicts its role or module | minor |
| a module (`core`, `inbound-*`, `outbound-*`) without `META-INF/beans.xml`, so its beans are not discovered | major |
| `jandex-maven-plugin` still in the parent pom (stale-index risk after IDE rebuilds; `beans.xml` replaces it) | minor |
| the README has no Architecture section, or its two links are missing or not commit permalinks | minor |

The current README links are in `${CLAUDE_SKILL_DIR}/templates/fragments/readme-architecture.md`.

Done when every checklist row is marked either finding or clean.

## 3. Report and fix

Show the findings grouped by severity, each with a file reference and the fix. Ask which to fix. Apply the approved fixes, then run `./mvnw verify` again. Done when the approved fixes are applied and the build is green.
