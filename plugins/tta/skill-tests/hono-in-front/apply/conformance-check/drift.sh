#!/usr/bin/env python3
"""drift.sh <project-dir>: plants the deviations the conformance check has to find (see setup) in a fresh project.
Edits the generated files in place, so the rest of them stays what the pinned tta generates."""
import re
import sys
from pathlib import Path

root = Path(sys.argv[1])
feature = root / "inbound-http-json-vm/src/main/java/org/acme/shop/feature"


def edit(path, *changes):
    text = path.read_text()
    for old, new in changes:
        assert text.count(old) == 1, f"{path.name} has changed shape: {old!r} occurs {text.count(old)} times"
        text = text.replace(old, new)
    path.write_text(text)


edit(feature / "reservation/ReservationActionReceiver.java",
     ("import jakarta.ws.rs.PathParam;\n", "import jakarta.ws.rs.PathParam;\nimport jakarta.ws.rs.Produces;\n"),
     ("\t// No @Produces: see request.\n", "\t@Produces(MediaType.APPLICATION_JSON)\n"))

edit(feature / "order/kitchen-page.ts", ("</h1>\n", "</h1>\n\t<p class=\"mb-4\">Oldest orders first</p>\n"))

edit(root / "kubernetes/deployment.yaml",
     ("              port: 3000\n              path: /q/health/ready\n",
      "              port: 8080\n              path: /q/health/ready\n"))

edit(root / "app-server/src/main/resources/application.properties",
     ("%prod.quarkus.http.host-validation.require-localhost=false\n", ""))

main = root / "ui-hono/src/main.ts"
text, n = re.subn(r"\n/\*\n \* As a container's first process.*?\*/\nprocess\.once\(\"SIGTERM\".*?\n\}\);\n", "\n", main.read_text(), flags=re.S)
assert n == 1, "main.ts has changed shape: no SIGTERM handler"
main.write_text(text)
