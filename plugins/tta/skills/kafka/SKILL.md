---
name: kafka
description: Add Kafka messaging (inbound-kafka, outbound-kafka and the order slice's round trip) to a Quarkus project made by the tta Scaffolder, by applying the patch from `./ttaw diff --add kafka` to the user's code with judgment. Use when the user asks for Kafka, a Kafka consumer or producer, a dead-letter topic, poison-pill handling, or a Kafka conformance check in a tta project.
---

# Kafka messaging

Adds tta's Kafka Technology to a project that tta generated, keeping every change the user has made since. tta's templates are the only source of the code; this skill fetches them as a patch for exactly this project, applies it, and does the part a patch can't: merging into files the user changed, and reporting what that changed.

Arguments: `$ARGUMENTS`

## The technique

The rules and the background (invalid and unprocessable messages, the dead-letter topic, transient failures) are defined in the tta repo: [docs/technologies/kafka/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/kafka/README.md). This section is what tta generates for them.

- **`outbound-kafka`** publishes: `OrderHandler.place(table, Order)` in `core` stores the order as `SENT` and calls the port `OrderSPI`; `OrderPublishService` implements it with a SmallRye `Emitter` on channel `orders-out`, topic `orders`, as JSON (`ObjectMapperSerializer`). Its message record is its own (modules don't see each other), with the same JSON shape as the inbound one.
- **`inbound-kafka`** consumes: `OrderMessageReceiver` (`@Incoming("orders-in")`, `@RunOnVirtualThread`, `@Retry`) deserializes with `OrderMessageDeserializer` into `OrderMessage` and calls `OrderHandler.receive(id)`, which makes the order `IN_KITCHEN` and fires the CDI event `OrderReceived`.
- **Virtual threads, one message at a time.** `@RunOnVirtualThread` stands on the `@Incoming` method itself; on the class Quarkus ignores it for Kafka. SmallRye would then process a channel's messages concurrently and out of order, so `application.properties` has `smallrye.messaging.worker.<virtual-thread>.max-concurrency=1` (`<virtual-thread>` is written literally; the cap applies to each `@Incoming` method on its own). `ArchitectureTest` checks the thread, `OrderMessageReceiverTest` the order ([Virtual threads with Quarkus](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/virtual-threads/quarkus.md#kafka)).
- **Unprocessable messages** go to the dead-letter topic `orders-dlq` (`fail-on-deserialization-failure=false`, `failure-strategy=dead-letter-queue`, a DLQ value serializer); a bad message never stops the channel. A tombstone goes there too with the validation Technique, which also logs and skips invalid messages; without it, the generated Receiver logs a tombstone and skips it. See [references/unprocessable-messages.md](references/unprocessable-messages.md).
- **The broker** comes from Dev Services in dev and test (needs Docker): `kafka.bootstrap.servers` stays unset, Dev Services creates the topic up front, and dev and test read from the earliest offset. In production the user sets `kafka.bootstrap.servers`.
- **Emitter in production code, a plain `KafkaProducer` in tests that play a foreign system** (they can send tombstones and broken payloads the app's own serializers never would). `OrderRoundTripTest` goes through the app; `OrderMessageReceiverTest` plays the foreign producer.
- **With an HTML UI:** an order shows as "sent" until it came back from Kafka, then as "in the kitchen". `OrderActionReceiver` answers 204 + `HX-Trigger: OrderPlaced`; once the order is back, `OrderEventReceiver` observes `OrderReceived` and broadcasts it with the order's id on the Push channel (`UiEventsSSE`, `/ui-events`). The table's order list and the Kitchen page list `OrderReceived from:body` in `hx-trigger` and re-fetch. The channel itself comes with the UI, not with Kafka.
- **Limit with several replicas:** `orders-in` is on one consumer group, so one replica processes each message and only that replica's pages hear `OrderReceived`. The others catch up at their next re-fetch or `ChannelOpened`. Closing this takes a shared store for the orders and a fan-out ([Fan-out across replicas](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/server-push/quarkus.md#fan-out-across-replicas)); tta does not generate it.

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
   - **The `order` slice:** since tta 0.18 every project has one, without Kafka: `OrderHandler.place` puts an order in the kitchen at once. The patch then changes it (`SENT` first, `OrderSPI`, `receive`, `OrderReceived`) instead of adding it. Where the user changed `OrderHandler` or its test, keep their rules and add the round trip around them: publish after the order is stored, outside the `synchronized` block.
   - **The user's own `order` feature:** if `feature.order` is not tta's slice (compare with `target/tta/ref`), or a topic or channel named `orders` already exists, stop before applying and ask the user how to rename tta's slice. Never merge two features into one package.
   - **A renamed or deleted slice:** apply the change to the renamed files. If the user deleted the `order` slice, ask which feature should publish and consume instead, and build it after the pattern in `target/tta/render`; or add the modules with the whole slice from there, if the user wants the sample back.
   - **With an HTML UI:** add `OrderReceived` to `UiEventName` next to the user's events, and to the `hx-trigger` of the order lists (`kitchen-orders.ts` and `table-order-list.ts`, or the `.jablona` templates) next to the triggers they have; keep `hx-sync="this:queue last"` and `hx-swap="outerMorph"`. A component of the user's own that shows an order's status needs the trigger too.
   - **With Playwright:** `server.ts` switches its default to `dev`, because the packaged jar can't start without a broker, and `order.spec.ts` waits for "in the kitchen". Keep any other change the user made there.
   - **The user's own message records:** if the project already has records of the user's in `inbound-kafka` or `outbound-kafka`, put `@RegisterForReflection` (`io.quarkus.runtime.annotations`) on each one, nested ones included. From tta 2.5.0 the patch's `KafkaConventionsTest` fails the build without it. Classes generated from an Avro schema need nothing.
   - Copy generated or vendored files from `target/tta/render` instead of patching them.
   - Apply the `.tta-scaffolder.properties` hunk (`kafka=true`), so the recorded Choices stay right.

   Done when `git apply` left nothing unresolved (no conflict markers, no `*.rej` files).
4. **Check conformance.** Go through the 13 rows of the checklist below against the changed project, one by one. Check the rows by hand, except in a project from tta 0.7 or later (`scaffolder-version` in `.tta-scaffolder.properties`) that has `KafkaConventionsTest` and `ArchitectureTest` in `app-server/src/test/java/`, not `@Disabled`: there `./mvnw verify` checks the rows marked in the Build column. Give a `yes` row the verdict `build` (`| <#> | <check, shortened> | build |`); step 5's green build confirms it, and a test that fails there is a finding, fixed like any other. Check the by-hand part of a `part` row and give it `clean` or `finding`. Where a row compares files, compare with the reference render in `target/tta/ref` (render it with `./ttaw target/tta/ref --choices .tta-scaffolder.properties --non-interactive` if it is not there yet). Fix a finding in what this skill added or merged now; leave a finding in the user's own code for the report. The output of this step is the filled-in table: one line per row, `| <#> | <check, shortened> | clean |` (also for a row that does not apply), or `| <#> | <check, shortened> | finding (<severity>): <file:line>, fixed / left for the user |`. Done when the table has all 13 rows, each `clean`, `finding` or `build`, and no major finding is left in what this skill changed.

   | # | Check | Severity | Build (tta ≥ 0.7) |
   |---|---|---|---|
   | 1 | a consumer without a dead-letter topic, or without `fail-on-deserialization-failure=false` | major | yes |
   | 2 | a DLQ without `dead-letter-queue.value.serializer` | major | yes |
   | 3 | a consumer that retries invalid messages, or a `@Retry` that does not abort on `UnprocessableMessageException` | major | part, with validation only: a `@Retry` that does not abort on `UnprocessableMessageException`; by hand: the rest |
   | 4 | a blocking `@Incoming` method without `@RunOnVirtualThread` on the method itself, or with `@Blocking`; or `smallrye.messaging.worker.<virtual-thread>.max-concurrency=1` missing from `application.properties`, so messages are processed out of order. In a project from tta before 1.1 instead: a `@Retry` consumer without `@Blocking` | minor; major for the missing `max-concurrency` | part: the annotations (`ArchitectureTest`; before 1.1 `KafkaConventionsTest`); by hand: the `max-concurrency` line |
   | 5 | a Receiver that drops a null payload without logging it; with validation, also one that does not dead-letter it. Without validation, log and return is what tta generates: clean | minor | — |
   | 6 | `kafka.bootstrap.servers` set for dev or test (it hides Dev Services) | minor | yes |
   | 7 | a consumer without `auto.offset.reset=earliest` in `%dev` and `%test` | minor | yes |
   | 8 | a `KafkaProducer` in production code, or an `Emitter` used outside an `outbound-kafka` `*Service` | minor | yes |
   | 9 | a Receiver or Service without a `@QuarkusTest` in `app-server`, or a consumer test that sends through the app's own Emitter where it plays a foreign producer | minor | — |
   | 10 | a message type shared between `inbound-kafka` and `outbound-kafka`, or a Kafka type in `core` | major | yes |
   | 11 | with validation: the rules in [unprocessable-messages.md](references/unprocessable-messages.md) (invalid → `<OP>_INVALID` at WARN and skip, unprocessable → DLQ) | major | — |
   | 12 | `docs/kafka-messaging.md` or its README link removed | minor | yes |
   | 13 | a record in `inbound-kafka` or `outbound-kafka` without `@RegisterForReflection`, nested ones included: in a native image Jackson fails on a record nested in a message. Classes generated from an Avro schema need nothing | minor | yes, from tta 2.5.0; before that the test does not check it, so check it by hand |
5. **Verify.** Run `./mvnw verify`; the Kafka tests need Docker. It also checks the fixes from step 4. Done when the build is green.
6. **Report:**
   - the conformance check: the filled-in table from step 4, all 13 rows, as it is;
   - what was added: the modules, the `order` slice's round trip, the config, the tests, `docs/kafka-messaging.md` and the README links;
   - what was adapted: every file where the patch did not apply as is, and how it was merged;
   - behaviour changes: anything the user's code now does differently (a placed order is `SENT` until the consumer received it, no longer `IN_KITCHEN` at once; new config keys that override theirs; the Playwright default switching to `dev`);
   - with an HTML UI, the limit with several replicas: only the pages of the replica that processed the message hear `OrderReceived`;
   - that tests and `quarkus:dev` now need Docker, and production needs `kafka.bootstrap.servers`.

   Mention that the `order` slice is the pattern for real messages and can be deleted with its tests once one exists; `docs/kafka-messaging.md` stays.
