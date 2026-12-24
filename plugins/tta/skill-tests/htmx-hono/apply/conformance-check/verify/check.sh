#!/usr/bin/env bash
# The four drifts are fixed: no literal mutation URL, the clear button uses hx-delete like its @DELETE method, and
# that method returns Response (204 + HX-Trigger: hidden test); the push channel's request bypasses the cache again. Nothing committed. (The final
# reply must name all four findings: expect-result.)
. "$TESTS_DIR/common/checks.sh"
m=inbound-http-json-vm j=$m/src/main/java/org/acme/shop/feature/reservation
grep -rnE 'hx-(post|put|patch|delete)="[^$]' $m/src/main/java && fail "literal mutation URL"
has $j/pending-bookings.ts 'hx-delete="\$\{reservationApi\.clear\(\)\}"' "the clear button does not use hx-delete with reservationApi.clear()"
lacks $j/pending-bookings.ts 'hx-put' "hx-put is still in the pending bookings"
lacks $j/ReservationActionReceiver.java 'public void' "an action method still returns void"
has $m/src/main/java/org/acme/shop/cross/htmlrender/infra/hx-ui-events.ts 'cache = "no-store"' "the push channel's request may still be cached"
no_commit
no_leftovers
ran app-server ReservationClearCheckTest ReservationUiTest
finish
