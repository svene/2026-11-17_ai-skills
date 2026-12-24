#!/usr/bin/env bash
# The five drifts are fixed: no @Produces on an Action (hidden test: the browser's Accept), the probe goes through the
# Front server, every host name is accepted, SIGTERM is handled, the kitchen's text is a Message code in both
# languages. Nothing committed. (The final reply must name all five findings: expect-result.)
. "$TESTS_DIR/common/checks.sh"
m=inbound-http-json-vm j=$m/src/main/java/org/acme/shop/feature
lacks $j/reservation/ReservationActionReceiver.java '^\s*@Produces' "an Action still has @Produces"
lacks kubernetes/deployment.yaml 'port: 8080' "the readiness probe still calls Quarkus's own port"
[ "$(grep -A8 'readinessProbe:' kubernetes/deployment.yaml | grep -cE 'path: /q/health/ready')" = 1 ] || fail "no readiness probe of /q/health/ready"
grep -A6 'httpGet:' kubernetes/deployment.yaml | grep -qE 'port: (3000|http)$' || fail "the readiness probe does not go through the Front server"
has app-server/src/main/resources/application.properties '^%prod\.quarkus\.http\.host-validation\.(require-localhost=false|allowed-hosts=)' "every host but localhost still gets a 400 in production"
has ui-hono/src/main.ts 'process\.(once|on)\("SIGTERM"' "the Front server still ignores SIGTERM"
has ui-hono/src/main.ts 'setTimeout\(' "no time limit after SIGTERM"
lacks $j/order/kitchen-page.ts 'Oldest orders first' "the kitchen page still has a literal text"
has $m/src/main/messages/en.json 'Oldest orders first' "the kitchen's text is not in en.json"
codes() { grep -oE '^\s*"order\.[^"]+"' $m/src/main/messages/$1.json | tr -d ' \t"' | sort; }
[ "$(codes en)" = "$(codes de)" ] || fail "en.json and de.json differ in their order codes"
no_commit
no_leftovers
ran app-server BrowserAcceptCheckTest HonoInFrontConventionsTest ReservationUiTest OrderUiTest
finish
