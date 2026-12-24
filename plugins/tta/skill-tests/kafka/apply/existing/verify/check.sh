#!/usr/bin/env bash
# Kafka is in (both modules, the order slice's round trip up to the page, the channel configuration), the user's edits are kept,
# the order tests ran against a Dev Services broker, nothing is committed.
set -euo pipefail
. "$TESTS_DIR/common/checks.sh"

p=org/acme/shop
choice kafka true
for m in inbound-kafka outbound-kafka; do
  has pom.xml "<module>$m</module>" "$m not in the parent's modules"
  has app-server/pom.xml "<artifactId>$m</artifactId>" "app-server does not depend on $m"
  [ -f $m/src/main/resources/META-INF/beans.xml ] || fail "$m has no beans.xml"
done
[ -f core/src/main/java/$p/feature/order/OrderHandler.java ] || fail "no OrderHandler in core"
[ -f core/src/main/java/$p/feature/order/OrderSPI.java ] || fail "no OrderSPI in core"
has outbound-kafka/src/main/java/$p/feature/order/OrderPublishService.java 'implements OrderSPI' "OrderPublishService implements no OrderSPI"
[ -f inbound-kafka/src/main/java/$p/feature/order/OrderMessageReceiver.java ] || fail "no OrderMessageReceiver"
receiver=inbound-kafka/src/main/java/$p/feature/order/OrderMessageReceiver.java
has $receiver '@RunOnVirtualThread' "OrderMessageReceiver does not run on a virtual thread"
lacks $receiver '@Blocking' "OrderMessageReceiver is @Blocking"
ui=inbound-http-json-vm/src/main/java/$p
[ -f $ui/feature/order/OrderEventReceiver.java ] || fail "no OrderEventReceiver"
has $ui/cross/htmlrender/app/UiEventName.java 'OrderReceived' "UiEventName lacks OrderReceived"
for t in kitchen-orders table-order-list; do
  has $ui/feature/order/$t.ts 'eventName\("OrderReceived"\)' "$t.ts does not re-fetch on OrderReceived"
done
props=app-server/src/main/resources/application.properties
has $props '^mp\.messaging\.outgoing\.orders-out\.connector=smallrye-kafka' "orders-out is not configured"
has $props '^mp\.messaging\.incoming\.orders-in\.failure-strategy=dead-letter-queue' "orders-in has no dead-letter queue"
has $props '^smallrye\.messaging\.worker\.<virtual-thread>\.max-concurrency=1$' "messages are not capped to one at a time"
lacks $props '^kafka\.bootstrap\.servers=' "kafka.bootstrap.servers is set (Dev Services would not start)"
has app-server/pom.xml 'quarkus-smallrye-health' "the user's health dependency is gone"
has README.md '^## Operations$' "the user's Operations section is gone"
has inbound-http-jsonapi/src/main/java/$p/feature/reservation/ReservationReceiver.java 'must be at most 20' "the user's rule is gone"
unchanged core/src/main/java/$p/feature/customer core/src/main/java/$p/feature/reservation inbound-http-jsonapi
no_commit
no_leftovers
ran app-server OrderMessageReceiverTest OrderRoundTripTest OrderUiTest ReservationUiTest ReservationLimitTest CustomerReceiverTest HealthTest ArchitectureTest
finish
