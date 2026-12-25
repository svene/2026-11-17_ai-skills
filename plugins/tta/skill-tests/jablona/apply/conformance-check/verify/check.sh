#!/usr/bin/env bash
# The five drifts are fixed: no @Produces on an Action (hidden test: the browser's Accept), the kitchen page reads only
# its view model and its text is a Message code in both languages, the Menu is boosted, the channel bypasses the HTTP
# cache. Nothing committed. (The final reply must name all five findings: expect-result.)
. "$TESTS_DIR/common/checks.sh"
m=inbound-http-json-vm j=$m/src/main/java/org/acme/shop messages=$m/src/main/resources/messages
lacks $j/feature/order/OrderActionReceiver.java '^\s*@Produces' "an Action still has @Produces"
lacks $j/feature/order/KitchenPage.jablona 'CDI|Arc|OrderHandler' "the kitchen page still asks a Handler"
lacks $j/feature/order/KitchenPage.jablona 'Oldest orders first' "the kitchen page still has a literal text"
has $messages/en.json 'Oldest orders first' "the kitchen's text is not in en.json"
codes() { grep -oE '^\s*"order\.[^"]+"' $messages/$1.json | tr -d ' \t"' | sort; }
[ "$(codes en)" = "$(codes de)" ] || fail "en.json and de.json differ in their order codes"
has $j/cross/htmlrender/infra/Shell.jablona 'hx-boost:inherited="true"' "the Menu is not boosted"
has $m/src/main/resources/META-INF/resources/assets/js/hx-ui-events.js 'cache = "no-store"' "the push channel's request goes through the HTTP cache"
no_commit
no_leftovers
ran app-server BrowserAcceptCheckTest JablonaConventionsTest HtmlRenderTest ReservationUiTest OrderUiTest
finish
