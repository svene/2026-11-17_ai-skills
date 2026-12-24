---
name: openapi
description: Add spec-first OpenAPI (a hand-written OpenAPI 3.1 spec per inbound HTTP module, generated Contracts, a five-layer Contract test, Swagger UI in dev, a breaking-change check) to a Quarkus project made by the tta Scaffolder, by applying the patch from `./ttaw diff --add openapi` to the user's code with judgment. Use when the user asks for OpenAPI, Swagger, an API spec or contract tests, for putting an endpoint of their own into the spec, or for an OpenAPI conformance check in a tta project.
---

# Spec-first OpenAPI

Adds tta's OpenAPI Technique to a project that tta generated, keeping every change the user has made since. tta's templates are the only source of the code; this skill fetches them as a patch for exactly this project, applies it, and does the part a patch can't: merging into files the user changed, and bringing the user's own endpoints under the spec.

Arguments: `$ARGUMENTS`

## The technique

The rules and the background are defined in the tta repo: [the Technique](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/openapi/README.md), [with Quarkus](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/openapi/quarkus.md), [the JSON API](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/http-jsonapi/openapi.md), [the view models](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/http-json-vm/openapi.md), [ADR 0004](https://github.com/svene/2026-12-06_tta/blob/main/docs/adr/0004-spec-first-openapi.md) and [ADR 0008](https://github.com/svene/2026-12-06_tta/blob/main/docs/adr/0008-contracts-in-their-feature-slice.md). This section is what tta generates for them.

- **One spec per inbound HTTP module**, `src/main/openapi/<module>.yaml`, OpenAPI 3.1, written by hand. It is the source of truth; the code follows it.
- **Contracts are generated, Wire types are not.** openapi-generator writes one interface `<Tag>Contract` per tag into the feature's own slice, with one execution per feature in the module's pom. The Receiver implements it and has no path, verb or media type of its own. Request and response bodies stay hand-written records, linked by `schemaMappings`.
- **Input is text.** The spec says `type: integer`, the request record has a `String`, so a wrong type is a violation like any other. `format: typed` in the spec makes one field typed.
- **The Contract test has five layers:**

  | # | Layer | Where |
  |---|---|---|
  | 1 | the Receivers implement the Contracts | the compiler |
  | 2 | each record matches its schema, both ways | `WireTypeStructureTest` in each module with a spec |
  | 3 | each request schema's `example` without one required field is a `400` pointing at it | `RequiredFieldsTest` in `app-server` |
  | 4 | every RestAssured exchange of every `@QuarkusTest` conforms to the spec | `ContractFilter`, registered by `ContractCallback` |
  | 5 | every documented response was produced by a test, and nothing undocumented was seen | `ContractCoverageTest`, runs last |

- **`@InvalidInput`** marks a test (method or class) that sends what the spec forbids, on purpose. Its requests are not validated and its exchanges don't count as undocumented; its responses are validated where the spec documents them.
- **The committed file is served unchanged** at `/openapi/<module>.yaml`. Nothing is scanned or generated from the code: `/q/openapi` is a `404`. Swagger UI is at `/q/swagger-ui/`, in dev and test only.
- **`bin/openapi-breaking [base-ref]`** compares each spec with `origin/main` (needs [oasdiff](https://github.com/oasdiff/oasdiff)); `.github/workflows/openapi.yml` runs it on each pull request. `./mvnw verify` does not run it.
- **With an HTML UI** the view models get their spec too: it replaces Java as the source of the route names, event names and types ([own-endpoints.md](references/own-endpoints.md#view-model-routes-actions-and-pages)). The wire stays the same.

## Inputs

| Input | Default |
|---|---|
| project directory | the current directory |

**Never commit.** The changes are left for the user to review.

## Steps

1. **Check the precondition.** The project root must have `./ttaw` and `.tta-scaffolder.properties`. If either is missing, stop: the project was not made by the tta Scaffolder. Tell the user to generate a project with tta and move their code into it; other projects are not supported. Nothing is changed. Windows is not supported (`ttaw` is a POSIX shell script).

   Then read `.tta-scaffolder.properties`. With `openapi=true`, the Technique is there already: to put an endpoint into the spec, follow [references/own-endpoints.md](references/own-endpoints.md); otherwise run the conformance check ([references/conformance-check.md](references/conformance-check.md)). With `openapi=false`, go on. With no `openapi` key, or `scaffolder-version` before 0.10, that tta version has no OpenAPI: stop and say so.
2. **Get the reference patch.** Ask the user to commit or stash first if the working tree is not clean, so the result can be reviewed as one diff. Then:
   ```sh
   rm -rf target/tta
   mkdir -p target/tta
   ./ttaw diff --add openapi --target target/tta/render > target/tta/openapi.patch
   ```
   `target/tta/` is scratch inside the project: `target/` is git-ignored, and nothing is written outside the project. It starts empty because tta refuses a non-empty directory. Keep it until step 6's report is written (step 4 compares against the reference render in it), then delete it.
   Exit 2 is a usage error (for example, OpenAPI is already present): show the message and stop. Exit 1: show the error and stop. A missing JBang means the user has to install it (<https://www.jbang.dev>). Done when the patch is written and you know what it changes: list its files with `git apply --numstat target/tta/openapi.patch`, and read the specs, the poms and the Receivers in `target/tta/render`. With an HTML UI the patch is about 6000 lines; the rest need not be read in full.
3. **Apply it with judgment.**
   - Run `git apply --3way target/tta/openapi.patch`. Files the user never changed apply cleanly. A file with conflict markers: resolve it by hand so the result has both the user's edits and the Technique's.
   - **`patch does not apply` means that nothing was applied**, not one file. It happens with an HTML UI, when the user edited a file the patch deletes (`UiRouteName.java`, `UiPage.java`, `api.ts`: any project with a route or page of its own). Run it again with `--exclude='*/<file>'` for each file it names. Then move the user's part of such a file to where it lives now ([own-endpoints.md](references/own-endpoints.md#view-model-routes-actions-and-pages)), and delete the file if `target/tta/render` does not have it.
   - Watch the shared files the user may have edited: the parent `pom.xml` (versions and dependency management), `app-server/pom.xml` (dependencies; keep the user's, such as a health extension), `application.properties`, `README.md` (the Architecture link; keep the user's sections), the tests that get `@InvalidInput`. Copy `package-lock.json` from `target/tta/render`.
   - **The user's own endpoints.** The patch's specs describe only tta's slices, and the build fails until they describe every endpoint: `everyRecordHasASchema` for a Wire type, `nothingUndocumentedWasSeen` for an exchange. Find them: the Receivers under `inbound-http-*/src/main/java` that `target/tta/render` does not have, or that have a method there it lacks. Put each into the spec with [references/own-endpoints.md](references/own-endpoints.md). `NOT_WIRE_TYPES` and `@InvalidInput` are not a way around this.
   - **User rules on tta's endpoints.** Where the user added a rule to a Receiver's `validate()` or to a Domain value (at most 20 persons, say), state it in that field's schema (`maximum: 20`), in each spec whose Receiver checks it. No test compares the two, so look for these rules: render what tta generated before this change (`git show HEAD:.tta-scaffolder.properties > target/tta/before.properties`, then `./ttaw target/tta/before --choices target/tta/before.properties --non-interactive`), and compare its Receivers and `core` with the user's using `diff -r`. The spec must not promise a rule the Receiver does not check.
   - **The user's own tests** that send what the spec forbids fail with `… does not conform to <module>.yaml` and `validation.request…`: add `@InvalidInput` (`<root>.cross.contract.InvalidInput`) to the test method. `validation.response…` is different: the code or the spec is wrong, never the test.
   - **An OpenAPI setup of the user's own** (`quarkus-smallrye-openapi` in a pom before the patch, `@Operation` or `@Schema` in the code): the patch turns the scanned spec off, so `/q/openapi` becomes a `404`. Stop before applying and ask: whoever reads `/q/openapi` has to move to `/openapi/<module>.yaml`. The old generated document is a useful draft for the spec.
   - **A renamed or deleted slice:** apply the change to the renamed files, including `apisToGenerate`, `apiPackage` and `schemaMappings`. For a deleted slice, remove its tag, paths and schemas from each spec, and its execution and mappings from each pom.
   - **CI other than GitHub Actions:** leave `.github/workflows/openapi.yml` out, and tell the user to run `bin/openapi-breaking <target branch>` in theirs.
   - Apply the `.tta-scaffolder.properties` hunk (`openapi=true`), so the recorded Choices stay right.

   Done when no conflict markers or `*.rej` files are left and every endpoint of every inbound HTTP module is in its module's spec.
4. **Check conformance.** Go through the 17 rows of the checklist below against the changed project, one by one. The Build column says what `./mvnw verify` checks, as long as the named test is there and not `@Disabled`. Give a `yes` row the verdict `build` (`| <#> | <check, shortened> | build |`); step 5's green build confirms it, and a test that fails there is a finding, fixed like any other. Check the by-hand part of a `part` row and give it `clean` or `finding`. Where a row compares files, compare with the reference render in `target/tta/check` (what tta generates with OpenAPI: `./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`; ignore its `.git`). Fix a finding in what this skill added or merged now; leave a finding in the user's own code for the report. The output of this step is the filled-in table: one line per row, `| <#> | <check, shortened> | clean |` (also for a row that does not apply), or `| <#> | <check, shortened> | finding (<severity>): <file:line>, fixed / left for the user |`. Done when the table has all 17 rows, each `clean`, `finding` or `build`, and no major finding is left in what this skill changed.

   | # | Check | Severity | Build |
   |---|---|---|---|
   | 1 | an endpoint of an inbound HTTP module that is not in the module's spec. `/ui-events` (server-sent events) is outside it by design | major | part: an endpoint some test calls (`ContractCoverageTest`); by hand: one without a test |
   | 2 | a Receiver that does not implement its feature's Contract, or has `@Path`, a verb, `@Consumes`, `@Produces` or a parameter annotation of its own | major | — |
   | 3 | a spec that is not OpenAPI 3.1, a module with more than one spec, or a `$ref` into another file | minor | — |
   | 4 | an operation without an `operationId`, or without exactly one tag that names its feature (`<X>`; view models `<X>Ui`, `<X>Action`, `Pages`) | minor | — |
   | 5 | a response the Receiver can give that the spec does not document: go through each Receiver's returns and `@ServerExceptionMapper`s | major | part: a response some test produces (`ContractCoverageTest`); by hand: the others |
   | 6 | a documented response that no test produces | major | yes (`ContractCoverageTest`) |
   | 7 | a constraint in the spec (`required`, `minLength`, `minimum`, `maximum`, `pattern`, `enum`) that differs from what `parse()` or `validate()` checks, either way. tta 2.1.0 itself generates such a gap in the JSON API's spec: `name` and `item` lack `pattern: '\S'`, though a blank text is a `400` | major | part: `required` (`RequiredFieldsTest`); by hand: the rest |
   | 8 | errors: a `400` that is not `InvalidInput` (whose schema requires `errors`); a Business rule's `409` without a schema of its own over `ProblemDetail`; `405`, `406`, `415` or `500` repeated per operation instead of once in `info.description` | minor | — |
   | 9 | a request body schema without an `example` | minor | yes (`RequiredFieldsTest`) |
   | 10 | generator settings that differ from the reference: models, stubs or validation annotations generated, `apiPackage` at plugin level, no `returnResponse`; or Contracts committed or edited | major | — |
   | 11 | a feature without a generator execution of its own, or whose `apiPackage` is not its slice (a feature's Contract in `cross`, or in another feature). In a project from tta before 0.17, all Contracts in one cross slice are what tta generated: clean | major | part: a missing execution or tag (the compiler); by hand: the package |
   | 12 | a record that does not match its schema, or a typed field in a request record without `format: typed` | major | yes (`WireTypeStructureTest`) |
   | 13 | `NOT_WIRE_TYPES` in a `WireTypeStructureTest` names a record that a Receiver reads or answers | major | — |
   | 14 | a layer of the Contract test missing, `@Disabled` or weakened: compare `cross.contract` in `app-server` and in each module with the reference, and `META-INF/services/…QuarkusTestBeforeEachCallback` and `quarkus.test.class-orderer` in the test resources; `Contract.ALL` has every module with a spec | major | — |
   | 15 | `@InvalidInput` on a test whose request the spec allows (it hides an undocumented response), or on a class where only some methods need it. A class that has it in the reference (`RequiredFieldsTest`, `GlobalProblemMappersTest`, `HtmlRenderTest`) is clean | minor | — |
   | 16 | a second spec from the code, or a spec not served as committed: `mp.openapi.scan.disable=true` or `quarkus.smallrye-openapi.enabled=false` missing, `@Operation`/`@Schema` annotations in the code; Swagger UI in production (`quarkus.swagger-ui.always-include=true`) or without one of the specs | major | part: `/q/openapi` and the served files (`SpecServedTest`); by hand: the annotations and Swagger UI |
   | 17 | the breaking-change check gone: `bin/openapi-breaking`, or the CI step that runs it on every pull request | major | — |

   With `ui=htmx-hono`, some rows of the htmx-hono skill's checklist read differently from now on: see [its OpenAPI page](../htmx-hono/references/openapi.md#the-checklist). The same holds for `ui=hono-in-front` and [that skill's page](../hono-in-front/references/openapi.md#the-checklist), for `ui=hono-behind` and [its page](../hono-behind/references/openapi.md#the-checklist), and for `ui=jablona` and [its page](../jablona/references/openapi.md#the-checklist). The UI's conventions test, which the patch changes, checks most of them.
5. **Verify.** Run `./mvnw verify` (Kafka tests need Docker), the whole build: `ContractCoverageTest` fails when it runs alone. Layer 2 runs in the Technology modules, so its failures hide those of `app-server` until they are fixed. It also checks the fixes from step 4. If the project has `e2e-playwright/`, run `npm test` there too. Done when it is all green.
6. **Report:**
   - the conformance check: the filled-in table from step 4, all 17 rows, as it is;
   - what was added: the specs, the Contracts, the Contract test, Swagger UI, `bin/openapi-breaking` and its workflow;
   - what was adapted: every file where the patch did not apply as is, and how it was merged;
   - the user's own code: each endpoint put into the spec, records moved or renamed, rules stated in the spec, and tests marked `@InvalidInput`;
   - for the user to review: the spec of their endpoints is now their published API. Name each guess in it (a description, an `example`, which fields are required);
   - behaviour changes: `/openapi/<module>.yaml` is public in every environment, view-model routes included; `/q/openapi` is off; every new endpoint needs its spec first, and a test for each documented response;
   - that the breaking-change check skips a spec that is new on the branch, so it starts working once this change is on `main`.
