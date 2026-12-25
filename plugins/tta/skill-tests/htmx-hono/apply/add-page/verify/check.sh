#!/usr/bin/env bash
# The customer page follows the technique (Page table, route enum, a route table of its own that routes.ts joins, API client, a UiRouteSource, no
# literal mutation URL, texts in every language, a list that catches up, a link to its Page URL from the restaurant
# page), the reservation pages still work, the JSON API
# and the user's other edits are untouched, the hidden check and a customer UI test of the agent's own ran,
# nothing committed.
set -euo pipefail
. "$TESTS_DIR/common/checks.sh"

m=inbound-http-json-vm p=org/acme/shop
h=$m/src/main/java/$p/cross/htmlrender/app r=$m/src/main/java/$p/routes.ts
has $h/UiRouteName.java '^    CustomerPage,?$' "CustomerPage not in UiRouteName"
has $h/UiPage.java '"/customers", *"customer\.' "no page /customers with a Message code as its title in UiPage"
has $m/src/main/java/$p/feature/customer/customer-routes.ts '^\s*CustomerPage:' "CustomerPage not in customer-routes.ts"
has $r '\.\.\.customerRoutes' "routes.ts does not join customerRoutes"
has $r 'satisfies Record<UiRouteName, RouteDefinition>' "routes.ts lost satisfies"
has $h/api.ts 'new CustomerActionReceiverClient\(' "no CustomerActionReceiverClient in api.ts"
grep -qs 'implements UiRouteSource' $m/src/main/java/$p/feature/customer/*.java || fail "no customer UiRouteSource"
! grep -rnE 'hx-(post|put|patch|delete)="[^$]' $m/src/main/java || fail "literal mutation URL"
grep -rqsE 'href="/customers"' $m/src/main/java/$p/feature/reservation/ || fail "the restaurant page does not link the Page URL /customers"
! grep -rn 'hx-push-url' $m/src/main/java --include='*.ts' || fail "a pushed URL"
grep -rqs 'eventName("ChannelOpened")' $m/src/main/java/$p/feature/customer/ || fail "the customer list does not catch up on ChannelOpened"
codes=$(grep -oE '^\s*"customer\.[^"]+"' $m/src/main/messages/en.json | tr -d ' \t"' | sort)
[ -n "$codes" ] || fail "no customer texts in en.json"
[ "$codes" = "$(grep -oE '^\s*"customer\.[^"]+"' $m/src/main/messages/de.json | tr -d ' \t"' | sort)" ] || fail "en.json and de.json differ in their customer codes"
unchanged inbound-http-jsonapi app-server/pom.xml app-server/src/test/java/$p/feature/customer/CustomerReceiverTest.java
has README.md '^## Operations$' "the user's Operations section is gone"
no_commit
no_leftovers
ran app-server CustomerUiCheckTest PagesTest HtmxHonoConventionsTest ReservationUiTest CustomerReceiverTest ReservationLimitTest HealthTest ArchitectureTest
ls app-server/target/surefire-reports/ 2>/dev/null | grep -v CustomerUiCheckTest | grep -q 'TEST-.*Customer.*Ui.*Test.xml' || fail "no customer UI test of the agent's own"
finish
