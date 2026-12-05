# Kafka conformance check

For a tta project with `kafka=true`. Find every deviation, fix only what the user approves, and never commit. `docs/kafka-messaging.md` and the generated `order` slice are the reference; if the user changed or deleted the slice, use its copy in the reference render: what tta generates for this project's current Choices, `./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`, after `rm -rf target/tta/check` (tta refuses a non-empty directory; `target/` is git-ignored) (ignore its `.git`; it needs git `user.name` and `user.email`).

## 1. Build

Run `./mvnw verify` (needs Docker). A red Kafka test is a finding in itself; read its error before walking the checklist. Done when the build result is recorded.

## 2. Collect findings

Walk the checklist over `inbound-kafka`, `outbound-kafka`, `core`'s SPIs and Handlers, `app-server`'s `application.properties` and tests. Every row is either a finding or confirmed clean; each finding names its file and line.

| Check | Severity |
|---|---|
| a consumer without a dead-letter topic, or without `fail-on-deserialization-failure=false` | major |
| a DLQ without `dead-letter-queue.value.serializer` | major |
| a consumer that retries invalid messages, or a `@Retry` that does not abort on `UnprocessableMessageException` | major |
| a `@Retry` consumer without `@Blocking` | minor |
| a Receiver that drops a null payload silently instead of logging it and dead-lettering it | minor |
| `kafka.bootstrap.servers` set for dev or test (it hides Dev Services) | minor |
| a consumer without `auto.offset.reset=earliest` in `%dev` and `%test` | minor |
| a `KafkaProducer` in production code, or an `Emitter` used outside an `outbound-kafka` `*Service` | minor |
| a Receiver or Service without a `@QuarkusTest` in `app-server`, or a consumer test that sends through the app's own Emitter where it plays a foreign producer | minor |
| a message type shared between `inbound-kafka` and `outbound-kafka`, or a Kafka type in `core` | major |
| with validation: the rules in [unprocessable-messages.md](unprocessable-messages.md) (invalid → `<OP>_INVALID` at WARN and skip, unprocessable → DLQ) | major |
| `docs/kafka-messaging.md` or its README link removed | minor |

Done when every checklist row is marked either finding or clean.

## 3. Report and fix

Show the findings grouped by severity, each with a file reference and the fix. Ask which to fix. Apply the approved fixes, then run `./mvnw verify` again. Done when the approved fixes are applied and the build is green.
