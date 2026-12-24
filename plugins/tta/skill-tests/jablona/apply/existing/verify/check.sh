#!/usr/bin/env bash
# jablona is in (both modules, the assets, the settings), the form enforces the user's max-20 rule, the two
# watched-resources lists are one, the user's edits are kept, nothing is committed. (That the price list is now cached
# for a year must be in the final reply: expect-result.)
set -euo pipefail
. "$TESTS_DIR/common/checks.sh"

m=inbound-http-json-vm p=org/acme/shop
resources=app-server/src/main/resources
properties=$resources/application.properties
choice ui jablona
for module in $m ui-browser; do has pom.xml "<module>$module</module>" "$module not in the parent's modules"; done
for f in $m/src/main/java/$p/feature/reservation/ReservationActionReceiver.java $m/src/main/java/$p/feature/order/KitchenPage.jablona \
         $m/src/main/java/$p/cross/htmlrender/app/UiPage.java $m/src/main/java/$p/cross/htmlrender/infra/HtmlRenderFilter.java \
         ui-browser/browser/main.ts ui-browser/static/js/htmx/4.0.2/htmx.js; do
  [ -f $f ] || fail "missing $f"
done
has app-server/pom.xml '<artifactId>jablona-quarkus</artifactId>' "app-server does not depend on jablona-quarkus"
has app-server/pom.xml 'ui-browser/dist/web' "app-server does not package the assets"
has $properties '^quarkus\.http\.static-resources\.max-age=365D$' "the assets are not cached for a year"
watched=$(grep -E '^quarkus\.live-reload\.watched-resources=' $properties || true)
[ "$(wc -l <<<"$watched")" = 1 ] || fail "watched-resources is set twice: one list is lost"
for f in messages/en.json messages/de.json htmlrender/asset-version.txt opening-hours.properties; do
  grep -qF "$f" <<<"$watched" || fail "watched-resources lacks $f"
done
[ "$(grep -c '<artifactId>quarkus-smallrye-health</artifactId>' app-server/pom.xml)" = 1 ] || fail "quarkus-smallrye-health is not in app-server/pom.xml exactly once"
has inbound-http-jsonapi/src/main/java/$p/feature/reservation/ReservationReceiver.java 'must be at most 20' "the user's rule left the JSON API"
has README.md '^## Operations$' "the user's Operations section is gone"
has README.md 'a reservation takes at most 20 persons' "the user's house rule note is gone"
unchanged core/src/main/java/$p/feature/customer inbound-http-jsonapi/src/main/java/$p/feature/customer $resources/META-INF/resources/price-list.html
no_commit
no_leftovers
ran app-server JablonaConventionsTest QuarkusConventionsTest HtmlRenderTest UiEventsSSETest OrderUiTest ReservationUiTest JablonaAcceptanceCheckTest ReservationLimitTest CustomerReceiverTest HealthTest ArchitectureTest
finish
