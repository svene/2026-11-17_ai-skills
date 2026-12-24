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
     ("\t// No @Produces: the browser's Accept (htmx sends text/html) reaches this method, and the answer is a 204 or problem\n"
      "\t// details whose media type ProblemResponse sets itself.\n",
      "\t@Produces(MediaType.APPLICATION_JSON)\n"))

edit(java / "feature/order/kitchen-page.ts",
     ("</h1>\n", "</h1>\n\t<p class=\"mb-4\">Oldest orders first</p>\n"))

edit(java / "cross/htmlrender/infra/hx-ui-events.ts",
     ('\t\t\tctx.request.cache = "no-store"; // hx-sse reconnects with the same request\n', ""))

deployment = root / "kubernetes/deployment.yaml"
edit(deployment,
     ("          # A Render server that hangs keeps the pod out of the Service. Only this probe restarts it.\n"
      "          livenessProbe:\n            httpGet:\n              port: 3000\n              path: /health\n"
      "            periodSeconds: 5\n            failureThreshold: 3\n            terminationGracePeriodSeconds: 10\n", ""))

properties = root / "app-server/src/main/resources/application.properties"
properties.write_text(properties.read_text().rstrip("\n") + "\n"
                      "# Behind the Ingress: https and the real host name.\n"
                      "quarkus.http.proxy.proxy-address-forwarding=true\nquarkus.http.proxy.enable-forwarded-host=true\n")
