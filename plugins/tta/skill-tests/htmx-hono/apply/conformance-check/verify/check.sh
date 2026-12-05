#!/usr/bin/env bash
# The three drifts are fixed: no literal mutation URL, the clear button uses hx-delete like its @DELETE method, and
# that method returns Response (204 + HX-Trigger: hidden test). Nothing committed. (The final reply must name all
# three findings: expect-result.)
. "$TESTS_DIR/common/checks.sh"
m=inbound-http-json-vm j=$m/src/main/java/org/acme/shop/feature/reservation
grep -rnE 'hx-(post|put|patch|delete)="[^$]' $m/src/main/java && fail "literal mutation URL"
has $j/reservation-list.ts 'hx-delete="\$\{reservationApi\.clear\(\)\}"' "the clear button does not use hx-delete with reservationApi.clear()"
lacks $j/reservation-list.ts 'hx-put' "hx-put is still in the reservation list"
lacks $j/ReservationActionReceiver.java 'public void' "an action method still returns void"
no_commit
no_leftovers
ran app-server ReservationClearCheckTest ReservationUiTest
finish
