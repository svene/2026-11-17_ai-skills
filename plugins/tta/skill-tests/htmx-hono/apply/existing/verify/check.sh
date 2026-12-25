#!/usr/bin/env bash
# htmx-hono is in, the form enforces the user's max-20 rule, the user's edits are kept, nothing is committed.
set -euo pipefail
. "$TESTS_DIR/common/checks.sh"

m=inbound-http-json-vm p=org/acme/shop
choice ui htmx-hono
has pom.xml '<module>inbound-http-json-vm</module>' "inbound-http-json-vm not in the parent's modules"
for f in feature/reservation/ReservationActionReceiver.java feature/reservation/restaurant-page.ts \
         feature/order/kitchen-page.ts cross/htmlrender/app/UiPage.java \
         feature/order/order-routes.ts routes.ts cross/htmlrender/app/api.ts; do
  [ -f $m/src/main/java/$p/$f ] || fail "missing $m/.../$f"
done
has inbound-http-jsonapi/src/main/java/$p/feature/reservation/ReservationReceiver.java 'must be at most 20' "the user's rule left the JSON API"
has app-server/pom.xml 'quarkus-smallrye-health' "the user's health dependency is gone"
has README.md '^## Operations$' "the user's Operations section is gone"
has README.md 'a reservation takes at most 20 persons' "the user's house rule note is gone"
unchanged core/src/main/java/$p/feature/customer inbound-http-jsonapi/src/main/java/$p/feature/customer
no_commit
no_leftovers
ran app-server PagesTest HtmxHonoConventionsTest UiEventsSSETest OrderUiTest ReservationUiTest HtmxAcceptanceCheckTest ReservationLimitTest CustomerReceiverTest HealthTest ArchitectureTest
finish
