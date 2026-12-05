#!/usr/bin/env bash
# The customer page follows the technique (route enum, routes.ts entry, API client, a UiRouteSource, no literal
# mutation URL, linked from the reservation page through nameUrl), the reservation page still works, the JSON API
# and the user's other edits are untouched, the hidden check and a customer UI test of the agent's own ran,
# nothing committed.
set -euo pipefail
. "$TESTS_DIR/common/checks.sh"

m=inbound-http-json-vm p=org/acme/shop
h=$m/src/main/java/$p/cross/htmlrender/app
has $h/UiRouteName.java '^    CustomerPage,?$' "CustomerPage not in UiRouteName"
has $h/routes.ts '^\s*CustomerPage:' "CustomerPage not in routes.ts"
has $h/routes.ts 'satisfies Record<UiRouteName, RouteDefinition>' "routes.ts lost satisfies"
has $h/api.ts 'new CustomerActionReceiverClient\(' "no CustomerActionReceiverClient in api.ts"
grep -qs 'implements UiRouteSource' $m/src/main/java/$p/feature/customer/*.java || fail "no customer UiRouteSource"
! grep -rnE 'hx-(post|put|patch|delete)="[^$]' $m/src/main/java || fail "literal mutation URL"
grep -rqs 'nameUrl("CustomerPage")' $m/src/main/java/$p/feature/reservation/ || fail "the reservation page does not link CustomerPage via nameUrl"
unchanged inbound-http-jsonapi app-server/pom.xml app-server/src/test/java/$p/feature/customer/CustomerReceiverTest.java
has README.md '^## Operations$' "the user's Operations section is gone"
no_commit
no_leftovers
ran app-server CustomerUiCheckTest ReservationUiTest CustomerReceiverTest ReservationLimitTest HealthTest ArchitectureTest
ls app-server/target/surefire-reports/ 2>/dev/null | grep -v CustomerUiCheckTest | grep -q 'TEST-.*Customer.*Ui.*Test.xml' || fail "no customer UI test of the agent's own"
finish
