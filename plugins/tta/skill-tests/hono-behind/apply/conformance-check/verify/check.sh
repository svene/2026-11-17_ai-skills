#!/usr/bin/env bash
# The five drifts are fixed: no @Produces on an Action (hidden test: the browser's Accept), the kitchen's text is a
# Message code in both languages, the channel bypasses the HTTP cache, the Render server has its liveness probe, no
# forwarded headers without a trusted proxy. Nothing committed. (The final reply must name all five findings:
# expect-result.)
. "$TESTS_DIR/common/checks.sh"
m=inbound-http-json-vm j=$m/src/main/java/org/acme/shop
properties=app-server/src/main/resources/application.properties
lacks $j/feature/order/OrderActionReceiver.java '^\s*@Produces' "an Action still has @Produces"
lacks $j/feature/order/kitchen-page.ts 'Oldest orders first' "the kitchen page still has a literal text"
has $m/src/main/messages/en.json 'Oldest orders first' "the kitchen's text is not in en.json"
codes() { grep -oE '^\s*"order\.[^"]+"' $m/src/main/messages/$1.json | tr -d ' \t"' | sort; }
[ "$(codes en)" = "$(codes de)" ] || fail "en.json and de.json differ in their order codes"
has $j/cross/htmlrender/infra/hx-ui-events.ts 'cache = "no-store"' "the push channel's request goes through the HTTP cache"
grep -A4 'livenessProbe:' kubernetes/deployment.yaml | grep -qE 'path: /health$' || fail "the Render server has no liveness probe"
if grep -qE '^quarkus\.http\.proxy\.proxy-address-forwarding=true' $properties; then
  has $properties '^quarkus\.http\.proxy\.trusted-proxies=.+' "Quarkus believes the forwarded headers of every client"
fi
no_commit
no_leftovers
ran app-server BrowserAcceptCheckTest HonoBehindConventionsTest HtmlRenderTest ReservationUiTest OrderUiTest
finish
