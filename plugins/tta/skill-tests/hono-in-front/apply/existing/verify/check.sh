#!/usr/bin/env bash
# hono-in-front is in (both modules, the proxy and production settings, the Kubernetes example), the form enforces the
# user's max-20 rule, the health dependency is there once, the user's edits are kept, nothing is committed. (That the
# Compose file no longer reaches the app must be in the final reply: expect-result.)
set -euo pipefail
. "$TESTS_DIR/common/checks.sh"

m=inbound-http-json-vm p=org/acme/shop
properties=app-server/src/main/resources/application.properties
choice ui hono-in-front
for module in $m ui-hono; do has pom.xml "<module>$module</module>" "$module not in the parent's modules"; done
for f in $m/src/main/java/$p/feature/reservation/ReservationActionReceiver.java $m/src/main/java/$p/feature/order/kitchen-page.ts \
         $m/src/main/java/$p/cross/htmlrender/app/UiPage.java ui-hono/src/server.ts ui-hono/Dockerfile \
         app-server/src/main/docker/Dockerfile.jvm kubernetes/deployment.yaml ui-hono/dist/server.mjs; do
  [ -f $f ] || fail "missing $f"
done
has $properties '^quarkus\.http\.proxy\.trusted-proxies=127\.0\.0\.1$' "the Front server is not the trusted proxy"
has $properties '^%prod\.quarkus\.http\.host=127\.0\.0\.1$' "Quarkus does not listen on localhost only in production"
has $properties '^%prod\.quarkus\.http\.host-validation\.require-localhost=false$' "every host but localhost gets a 400 in production"
[ "$(grep -c '<artifactId>quarkus-smallrye-health</artifactId>' app-server/pom.xml)" = 1 ] || fail "quarkus-smallrye-health is not in app-server/pom.xml exactly once"
has app-server/pom.xml '<artifactId>inbound-http-json-vm</artifactId>' "app-server does not depend on $m"
has inbound-http-jsonapi/src/main/java/$p/feature/reservation/ReservationReceiver.java 'must be at most 20' "the user's rule left the JSON API"
has README.md '^## Operations$' "the user's Operations section is gone"
has README.md 'a reservation takes at most 20 persons' "the user's house rule note is gone"
[ -f compose.yaml ] || fail "the user's compose.yaml is gone"
unchanged core/src/main/java/$p/feature/customer inbound-http-jsonapi/src/main/java/$p/feature/customer
no_commit
no_leftovers
ran app-server HonoInFrontConventionsTest QuarkusConventionsTest UiEventsSSETest OrderUiTest ReservationUiTest FrontAcceptanceCheckTest ReservationLimitTest CustomerReceiverTest HealthTest ArchitectureTest
finish
