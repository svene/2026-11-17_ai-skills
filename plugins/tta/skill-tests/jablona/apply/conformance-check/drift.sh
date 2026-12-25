#!/usr/bin/env python3
"""drift.sh <project-dir>: plants the deviations the conformance check has to find (see setup) in a fresh project.
Edits the generated files in place, so the rest of them stays what the pinned tta generates."""
import sys
from pathlib import Path

root = Path(sys.argv[1])
java = root / "inbound-http-json-vm/src/main/java/org/acme/shop"


def edit(path, *changes):
    text = path.read_text()
    for old, new in changes:
        assert text.count(old) == 1, f"{path.name} has changed shape: {old!r} occurs {text.count(old)} times"
        text = text.replace(old, new)
    path.write_text(text)


edit(java / "feature/order/OrderActionReceiver.java",
     ("import jakarta.ws.rs.PathParam;\n", "import jakarta.ws.rs.PathParam;\nimport jakarta.ws.rs.Produces;\n"),
     ("\tpublic Response place(", "\t@Produces(\"application/json\")\n\tpublic Response place("))

edit(java / "feature/order/KitchenPage.jablona",
     ("import io.github.svene.jablona.Html;\n", "import io.github.svene.jablona.Html;\nimport jakarta.enterprise.inject.spi.CDI;\n"),
     ("</h1>\n", "</h1>\n\t<p class=\"mb-4\">Oldest orders first: ${CDI.current().select(OrderHandler.class).get().orders().size()}</p>\n"))

edit(java / "cross/htmlrender/infra/Shell.jablona", ('hx-boost:inherited="true">', 'hx-boost="true">'))

edit(root / "inbound-http-json-vm/src/main/resources/META-INF/resources/assets/js/hx-ui-events.js",
     ('ctx.request.cache = "no-store"; // hx-sse reconnects with the same request\n', "\n"))
