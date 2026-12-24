#!/usr/bin/env bash
# hono-behind is in (both modules, the assets, the settings, the Kubernetes example), the form enforces the user's
# max-20 rule, the health dependency is there once, the user's edits are kept, nothing is committed. (That the Compose
# file has to start the Render server too, and that the price list is now cached for a year, must be in the final reply:
# expect-result.)
set -euo pipefail
. "$TESTS_DIR/common/checks.sh"

m=inbound-http-json-vm p=org/acme/shop
resources=app-server/src/main/resources
properties=$resources/application.properties
choice ui hono-behind
for module in $m ui-hono; do has pom.xml "<module>$module</module>" "$module not in the parent's modules"; done
for f in $m/src/main/java/$p/feature/reservation/ReservationActionReceiver.java $m/src/main/java/$p/feature/order/kitchen-page.ts \
         $m/src/main/java/$p/cross/htmlrender/app/UiPage.java $m/src/main/java/$p/cross/htmlrender/infra/HtmlRenderFilter.java \
         $m/src/main/resources/htmlrender/error-5xx.html ui-hono/src/server.ts ui-hono/static/js/htmx/4.0.2/htmx.js ui-hono/Dockerfile \
         app-server/src/main/docker/Dockerfile.jvm kubernetes/deployment.yaml ui-hono/dist/server.mjs; do
  [ -f $f ] || fail "missing $f"
done
has app-server/pom.xml "<artifactId>$m</artifactId>" "app-server does not depend on $m"
has app-server/pom.xml 'ui-hono/dist/web' "app-server does not package the assets"
has $properties '^render-server\.url=' "Quarkus does not know the Render server"
has $properties '^quarkus\.http\.static-resources\.max-age=365D$' "the assets are not cached for a year"
has kubernetes/deployment.yaml 'livenessProbe:' "the Render server has no liveness probe"
[ "$(grep -c '<artifactId>quarkus-smallrye-health</artifactId>' app-server/pom.xml)" = 1 ] || fail "quarkus-smallrye-health is not in app-server/pom.xml exactly once"
has inbound-http-jsonapi/src/main/java/$p/feature/reservation/ReservationReceiver.java 'must be at most 20' "the user's rule left the JSON API"
has README.md '^## Operations$' "the user's Operations section is gone"
has README.md 'a reservation takes at most 20 persons' "the user's house rule note is gone"
has compose.yaml '"?80:8080"?' "the user's compose.yaml no longer publishes Quarkus"
lacks compose.yaml '^\s*-\s*"?([0-9.]+:)*3000(:3000)?"?\s*$' "compose.yaml publishes the Render server's port"
unchanged core/src/main/java/$p/feature/customer inbound-http-jsonapi/src/main/java/$p/feature/customer $resources/META-INF/resources/price-list.html
no_commit
no_leftovers
ran app-server HonoBehindConventionsTest QuarkusConventionsTest HtmlRenderTest UiEventsSSETest OrderUiTest ReservationUiTest BehindAcceptanceCheckTest ReservationLimitTest CustomerReceiverTest HealthTest ArchitectureTest
finish
