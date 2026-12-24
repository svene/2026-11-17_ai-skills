#!/usr/bin/env python3
"""drift.sh <project-dir>: plants the deviations the conformance check has to find (see setup) in a fresh project.
Edits the generated files in place, so the rest of them stays what the pinned tta generates."""
import sys
from pathlib import Path

root = Path(sys.argv[1])
java = "src/main/java/org/acme/shop"
vm = root / "inbound-http-json-vm"


def edit(path, *changes):
    text = path.read_text()
    for old, new in changes:
        assert text.count(old) == 1, f"{path.name} has changed shape: {old!r} occurs {text.count(old)} times"
        text = text.replace(old, new)
    path.write_text(text)


edit(root / "core" / java / "feature/reservation/ReservationHandler.java", (
    "    /** Every booking, oldest first. */\n    public synchronized",
    """    /** Forgets every booking and frees its table. */
    public synchronized void clear() {
        LOG.info("RESERVATIONS_CLEARED");
        bookings.stream().filter(b -> b.status() == BookingStatus.CONFIRMED).forEach(b -> tableHandler.free(b.table()));
        bookings.clear();
    }

    /** Every booking, oldest first. */
    public synchronized"""))

edit(vm / java / "feature/reservation/ReservationActionReceiver.java",
     ("import jakarta.ws.rs.Consumes;\n", "import jakarta.ws.rs.Consumes;\nimport jakarta.ws.rs.DELETE;\n"),
     ("\t@POST\n\t@Path(\"tables/{number}/leave\")",
      "\t@DELETE\n\t@Path(\"reservations\")\n\tpublic void clear() {\n\t\treservationHandler.clear();\n\t}\n\n"
      "\t@POST\n\t@Path(\"tables/{number}/leave\")"))

edit(vm / java / "feature/reservation/reservation-form.ts",
     ('hx-post="${reservationApi.request()}"', 'hx-post="/reservations"'))

edit(vm / java / "feature/reservation/pending-bookings.ts",
     ("nameUrl}", "nameUrl, reservationApi}"),
     ('${t("reservation.pending.empty")}</p>`}\n',
      '${t("reservation.pending.empty")}</p>`}\n'
      '\t\t<button class="button is-small" hx-put="${reservationApi.clear()}">${t("reservation.pending.clear")}</button>\n'))

for tag, text in (("en", "Clear"), ("de", "Leeren")):
    edit(vm / f"src/main/messages/{tag}.json",
         ('\t"reservation.pending.declined"', f'\t"reservation.pending.clear": "{text}",\n\t"reservation.pending.declined"'))

channel = vm / java / "cross/htmlrender/infra/hx-ui-events.ts"
channel.write_text("".join(
    line for line in channel.read_text().splitlines(keepends=True) if "ctx.request.cache" not in line))
assert "no-store" not in channel.read_text()
