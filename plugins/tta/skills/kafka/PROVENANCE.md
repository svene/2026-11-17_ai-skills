# Provenance

The Kafka Technology is defined in the tta repo, [docs/technologies/kafka/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/kafka/README.md): the rules and the background live there now. The code lives in the tta Scaffolder's `kafka` templates; this skill only applies them (`./ttaw diff`) and checks them. This file records where that code and the skill's rules first came from.

From [svene/2026-07-26_quarkus-hexagon-demo-mm-per-tech](https://github.com/svene/2026-07-26_quarkus-hexagon-demo-mm-per-tech/tree/b2f849396eb60a3aae38918c7fab3033c93bb1d9) at `b2f8493`:

- **The adapter shape** (an `Emitter` in an `outbound-kafka` `*Service`, a `*MessageReceiver` in `inbound-kafka`, message types per module, Dev Services): from the source's `inbound-kafka` and `outbound-kafka` modules, as triptych's former Kafka module patterns.
- **Invalid and unprocessable messages**, the background and the trade-off: [`docs/architecture/kafka-unprocessable-messages.md`](https://github.com/svene/2026-07-26_quarkus-hexagon-demo-mm-per-tech/blob/b2f849396eb60a3aae38918c7fab3033c93bb1d9/docs/architecture/kafka-unprocessable-messages.md), and the Kafka row of [`docs/architecture/validation.md`](https://github.com/svene/2026-07-26_quarkus-hexagon-demo-mm-per-tech/blob/b2f849396eb60a3aae38918c7fab3033c93bb1d9/docs/architecture/validation.md).
- **The consumer and its test**: modelled on [`FruitDeliveryReceiver`](https://github.com/svene/2026-07-26_quarkus-hexagon-demo-mm-per-tech/blob/b2f849396eb60a3aae38918c7fab3033c93bb1d9/inbound-kafka/src/main/java/org/svenehrke/triptychdemo/feature/fruit/FruitDeliveryReceiver.java), [`UnprocessableMessageException`](https://github.com/svene/2026-07-26_quarkus-hexagon-demo-mm-per-tech/blob/b2f849396eb60a3aae38918c7fab3033c93bb1d9/inbound-kafka/src/main/java/org/svenehrke/triptychdemo/cross/kafka/UnprocessableMessageException.java) and [`KafkaMalformedMessageTest`](https://github.com/svene/2026-07-26_quarkus-hexagon-demo-mm-per-tech/blob/b2f849396eb60a3aae38918c7fab3033c93bb1d9/app-server/src/test/java/org/svenehrke/triptychdemo/server/KafkaMalformedMessageTest.java).

The changes made when copying:

- **Failure strategy:** the standard `dead-letter-queue` replaces the custom `dead-letter-or-fail-stop`. As a result, a transient failure goes to the DLQ after its retries instead of stopping the channel (see `references/unprocessable-messages.md`). tta up to 1.0.0 also replaced the source's `@RunOnVirtualThread` with `@Blocking`; since 1.1.0 ([scaffolder#34](https://github.com/svene/2026-11-29_tta-scaffolder/issues/34)) it is `@RunOnVirtualThread` again, with `max-concurrency=1`.
- **Package:** `UnprocessableMessageException` moves from `cross.kafka` to `cross.messaging`.
- **Invalid messages** are logged at WARN as `<OP>_INVALID` and skipped by default; the dead-letter topic for them is optional, per consumer.
- **Example:** tta's `order` slice (`OrderPublishService`, `OrderMessageReceiver`, topics `orders` and `orders-dlq`) replaces the fruit delivery.

Previously split between the triptych skill (the Kafka module patterns, decided in [#11](https://github.com/svene/2026-11-17_ai-skills/issues/11)) and the validation skill (the Kafka boundary, decided in [#12](https://github.com/svene/2026-11-17_ai-skills/issues/12)). A skill of its own since the tta handover.
