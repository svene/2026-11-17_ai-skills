# Invalid and unprocessable messages

Nobody waits for a Kafka consumer's answer, so there is nobody to reject a message to. This reference is the rule for every consumer, whether tta generated it or the user wrote it. The rules are defined in the tta repo, [docs/technologies/kafka/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/kafka/README.md); the background on poison pills, DLQs and when stopping is right is in its [unprocessable-messages.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/kafka/unprocessable-messages.md).

## The two kinds

1. **Unprocessable**: not deserializable, a tombstone, or a structure the Receiver cannot read (such as a missing list). It goes to the **dead-letter topic** `<topic>-dlq`, which keeps the payload for replay. The Receiver's part of this (`UnprocessableMessageException`) comes with the validation Technique; without it, the generated Receiver logs a tombstone and skips it, and only what does not deserialize is dead-lettered.
2. **Invalid**, with the validation Technique: well-formed, but `parse()` returns `Invalid`. Log `<OP>_INVALID` at WARN with the violations (`FieldViolation.of(invalid.violations())`, the same field names as the HTTP boundaries) and topic/partition/offset when the consumer has them, then **skip**. Never retry: a retry would not make it valid.

   *Optional, per consumer:* an invalid message that must not be lost goes to the dead-letter topic too. The Receiver throws `cross.messaging.UnprocessableMessageException` with the violations as its message in the invalid branch. Ask the user for each consumer whose messages matter that much; skip is the default.

## The mechanics

- **Deserialization failures** never reach the Receiver: with `fail-on-deserialization-failure=false` and `failure-strategy=dead-letter-queue`, SmallRye sends the original bytes to the DLQ itself, with `dead-letter-reason`, `dead-letter-topic` and the other headers. The DLQ's value serializer must be set, because SmallRye cannot derive it from a custom deserializer.
- **Structural problems** the Receiver detects make it throw `UnprocessableMessageException`. The message is nacked, and the exception message becomes the `dead-letter-reason` header. A tombstone is written to the DLQ as JSON `null`, not as a tombstone.
- **`@Retry(…, abortOn = UnprocessableMessageException.class)`** retries any other exception, which is treated as transient (the database is down). The exception class, and with it the `abortOn`, comes with validation.
- **Thread and order:** `@RunOnVirtualThread` on the `@Incoming` method keeps the retries off the event loop and holds no platform thread while they wait. `smallrye.messaging.worker.<virtual-thread>.max-concurrency=1` keeps the messages one at a time and in order: while one is retried, the ones behind it wait. Without the line, SmallRye runs up to 1024 at once. Never use `@Blocking`; `ArchitectureTest` rejects it ([enforcement](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/virtual-threads/quarkus.md#enforcement)). Projects from tta before 1.1 have `@Blocking` instead of both.
- **Logging:** the Receiver logs `<OP>_RECEIVED` first, with `null payload (tombstone)` for a null. A retry runs `receive()` again, so `<OP>_RECEIVED` can appear more than once.

**Trade-off of the standard strategy.** After the retries, a transient failure **also goes to the DLQ**. If that must not happen (ordered events, data that must not be delayed silently), tell the user: the alternative is a custom strategy that stops the channel, so the message is processed again after a restart. tta does not generate it.

## Tests

A `@QuarkusTest` in `app-server` with a real broker (Dev Services, needs Docker), with plain `String` producers and consumers, so the test can send what no well-behaved producer would. `OrderMessageReceiverTest` is the pattern. Each case sends the bad message, then a valid one that must still be processed:

- an invalid message is skipped: it does not reach the Handler and is not on the DLQ
- `{not json` lands on the DLQ unchanged, with `dead-letter-topic` set to the source topic
- a tombstone lands on the DLQ with its reason

Without validation, `OrderMessageReceiverTest` has none of these three cases. In both variants it checks that messages are processed one at a time, in order: the Handler is slow on purpose, so the test fails without the concurrency cap.
