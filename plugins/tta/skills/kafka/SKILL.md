---
name: kafka
description: Add Kafka messaging (inbound-kafka, outbound-kafka and the order slice) to a Quarkus project made by the tta Scaffolder, by applying the patch from `./ttaw diff --add kafka` to the user's code with judgment. Use when the user asks for Kafka, a Kafka consumer or producer, a dead-letter topic, poison-pill handling, or a Kafka conformance check in a tta project.
---

# Kafka messaging

Adds tta's Kafka Technology to a project that tta generated, keeping every change the user has made since. tta's templates are the only source of the code; this skill fetches them as a patch for exactly this project, applies it, and does the part a patch can't: merging into files the user changed, and reporting what that changed.

Arguments: `$ARGUMENTS`

## The technique

The rules and the background (invalid and unprocessable messages, the dead-letter topic, transient failures) are defined in the tta repo: [docs/technologies/kafka/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/kafka/README.md). This section is what tta generates for them.

- **`outbound-kafka`** publishes: `OrderHandler.submit(Order)` in `core` calls the port `OrderSPI`; `OrderPublishService` implements it with a SmallRye `Emitter` on channel `orders-out`, topic `orders`, as JSON (`ObjectMapperSerializer`). Its message record is its own (modules don't see each other), with the same JSON shape as the inbound one.
- **`inbound-kafka`** consumes: `OrderMessageReceiver` (`@Incoming("orders-in")`, `@Blocking`, `@Retry`) deserializes with `OrderMessageDeserializer` into `OrderMessage`, maps it to an `Order` and calls `OrderHandler.receive`, which stores it and fires the CDI event `OrderReceived`.
- **Unprocessable messages** go to the dead-letter topic `orders-dlq` (`fail-on-deserialization-failure=false`, `failure-strategy=dead-letter-queue`, a DLQ value serializer); a bad message never stops the channel. With the validation Technique, invalid messages are logged and skipped: see [references/unprocessable-messages.md](references/unprocessable-messages.md).
- **The broker** comes from Dev Services in dev and test (needs Docker): `kafka.bootstrap.servers` stays unset, Dev Services creates the topic up front, and dev and test read from the earliest offset. In production the user sets `kafka.bootstrap.servers`.
- **Emitter in production code, a plain `KafkaProducer` in tests that play a foreign system** (they can send tombstones and broken payloads the app's own serializers never would). `OrderRoundTripTest` goes through the app; `OrderMessageReceiverTest` plays the foreign producer.
- **With htmx-hono:** an "Orders" section. `OrderActionReceiver` (POST `/orders`) answers 204 + `HX-Trigger: OrderSubmitted`; once the order came back from Kafka, `OrderEventReceiver` pushes `OrderReceived` over server-sent events (`UiEventsSSE`, `/ui-events`), and `js/ui-events.js` turns it into a body event that re-fetches the list.

The generated `docs/kafka-messaging.md` explains all of this in the project itself, including how to add another message. Read it after the patch is applied and follow it for new messages.

## Inputs

| Input | Default |
|---|---|
| project directory | the current directory |

**Never commit.** The changes are left for the user to review.

## Steps

1. **Check the precondition.** The project root must have `./ttaw` and `.tta-scaffolder.properties`. If either is missing, stop: the project was not made by the tta Scaffolder (0.6.0 or later). Tell the user to generate a project with tta and move their code into it; other projects are not supported. Nothing is changed. Windows is not supported (`ttaw` is a POSIX shell script).

   Then read `.tta-scaffolder.properties`. With `kafka=true`, Kafka is there already: run the conformance check ([references/conformance-check.md](references/conformance-check.md)), or, for a new message, follow `docs/kafka-messaging.md` ("Adding another message"). Otherwise go on.
2. **Get the reference patch.** Ask the user to commit or stash first if the working tree is not clean, so the result can be reviewed as one diff. Then:
   ```sh
   rm -rf target/tta
   mkdir -p target/tta
   ./ttaw diff --add kafka --target target/tta/render > target/tta/kafka.patch
   ```
   `target/tta/` is scratch inside the project: `target/` is git-ignored, and nothing is written outside the project. It starts empty because tta refuses a non-empty directory. Keep it until step 6's report is written (step 4 compares against the reference render in it), then delete it.
   Exit 2 is a usage error (for example, Kafka is already present): show the message and stop. Exit 1: show the error and stop. A missing JBang means the user has to install it (<https://www.jbang.dev>). Done when the patch is written. Read it whole before applying it: it is the reference for this project's Choices and tta version, and it includes the change to `.tta-scaffolder.properties`.
3. **Apply it with judgment.**
   - Run `git apply --3way target/tta/kafka.patch`. Files the user never changed apply cleanly. Where the user changed a file, `--3way` merges when the generated version is in git history; otherwise the hunk is a conflict or rejected. To see what the user changed, compare with the reference render (`./ttaw target/tta/ref --choices .tta-scaffolder.properties --non-interactive`; ignore its `.git`). Resolve each one by hand so the result has both the user's edits and the Technique's.
   - Watch the shared files, which most users edit: the parent `pom.xml` (modules), `app-server/pom.xml` (dependencies; keep the user's, such as a health extension), `app-server/src/main/resources/application.properties` (merge the Kafka block into the user's config; keep their keys), `README.md` (the Architecture link; keep the user's sections), `.gitignore`.
   - **The user's own `order` feature:** if `feature.order`, an `Order` type or a topic or channel named `orders` already exists, stop before applying and ask the user how to rename tta's slice. Never merge two features into one package.
   - **A renamed or deleted slice** the patch touches (with htmx-hono, the patch adds the Orders section to the page that `reservation` provides): apply the change to the renamed file; for a deleted one, ask the user where the section goes, or leave it out and say so.
   - **Hand-edited enums and route tables** (`UiRouteName`, `UiEventName`, `routes.ts`, `api.ts`, `index.html` with htmx-hono): add the order entries next to the user's.
   - **With Playwright:** `server.ts` switches its default to `dev`, because the packaged jar can't start without a broker. Keep any other change the user made there.
   - Copy generated or vendored files from `target/tta/render` instead of patching them.
   - Apply the `.tta-scaffolder.properties` hunk (`kafka=true`), so the recorded Choices stay right.

   Done when `git apply` left nothing unresolved (no conflict markers, no `*.rej` files).
4. **Check conformance.** Go through the 12 rows of the checklist below against the changed project, one by one. Check the rows by hand, except in a project from tta 0.7 or later (`scaffolder-version` in `.tta-scaffolder.properties`) that has `KafkaConventionsTest` in `app-server/src/test/java/`, not `@Disabled`: there `./mvnw verify` checks the rows marked in the Build column. Give a `yes` row the verdict `build` (`| <#> | <check, shortened> | build |`); step 5's green build confirms it, and a test that fails there is a finding, fixed like any other. Check the by-hand part of a `part` row and give it `clean` or `finding`. Where a row compares files, compare with the reference render in `target/tta/ref` (render it with `./ttaw target/tta/ref --choices .tta-scaffolder.properties --non-interactive` if it is not there yet). Fix a finding in what this skill added or merged now; leave a finding in the user's own code for the report. The output of this step is the filled-in table: one line per row, `| <#> | <check, shortened> | clean |` (also for a row that does not apply), or `| <#> | <check, shortened> | finding (<severity>): <file:line>, fixed / left for the user |`. Done when the table has all 12 rows, each `clean`, `finding` or `build`, and no major finding is left in what this skill changed.

   | # | Check | Severity | Build (tta ≥ 0.7) |
   |---|---|---|---|
   | 1 | a consumer without a dead-letter topic, or without `fail-on-deserialization-failure=false` | major | yes |
   | 2 | a DLQ without `dead-letter-queue.value.serializer` | major | yes |
   | 3 | a consumer that retries invalid messages, or a `@Retry` that does not abort on `UnprocessableMessageException` | major | part, with validation only: a `@Retry` that does not abort on `UnprocessableMessageException`; by hand: the rest |
   | 4 | a `@Retry` consumer without `@Blocking` | minor | yes |
   | 5 | a Receiver that drops a null payload silently instead of logging it and dead-lettering it | minor | — |
   | 6 | `kafka.bootstrap.servers` set for dev or test (it hides Dev Services) | minor | yes |
   | 7 | a consumer without `auto.offset.reset=earliest` in `%dev` and `%test` | minor | yes |
   | 8 | a `KafkaProducer` in production code, or an `Emitter` used outside an `outbound-kafka` `*Service` | minor | yes |
   | 9 | a Receiver or Service without a `@QuarkusTest` in `app-server`, or a consumer test that sends through the app's own Emitter where it plays a foreign producer | minor | — |
   | 10 | a message type shared between `inbound-kafka` and `outbound-kafka`, or a Kafka type in `core` | major | yes |
   | 11 | with validation: the rules in [unprocessable-messages.md](references/unprocessable-messages.md) (invalid → `<OP>_INVALID` at WARN and skip, unprocessable → DLQ) | major | — |
   | 12 | `docs/kafka-messaging.md` or its README link removed | minor | yes |
5. **Verify.** Run `./mvnw verify`; the Kafka tests need Docker. It also checks the fixes from step 4. Done when the build is green.
6. **Report:**
   - the conformance check: the filled-in table from step 4, all 12 rows, as it is;
   - what was added: the modules, the `order` slice, the config, the tests, `docs/kafka-messaging.md` and the README link;
   - what was adapted: every file where the patch did not apply as is, and how it was merged;
   - behaviour changes: anything the user's code now does differently (a changed start page, new config keys that override theirs, the Playwright default switching to `dev`);
   - that tests and `quarkus:dev` now need Docker, and production needs `kafka.bootstrap.servers`.

   Mention that the `order` slice is the pattern for real messages and can be deleted with its tests once one exists; `docs/kafka-messaging.md` stays.
