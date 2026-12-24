package org.acme.shop.feature.reservation;

import io.smallrye.common.annotation.RunOnVirtualThread;
import jakarta.inject.Inject;
import jakarta.ws.rs.POST;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.Produces;
import jakarta.ws.rs.QueryParam;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;

/** Adds a sample reservation for a demo, e.g. POST /api/reservations/sample?persons=4. */
@RunOnVirtualThread
@Path("/api/reservations/sample")
public class ReservationSampleReceiver {

    @Inject
    ReservationHandler reservationHandler;

    @POST
    @Produces(MediaType.APPLICATION_JSON)
    public Response addSample(@QueryParam("persons") int persons) {
        return Response.accepted(BookingJson.of(reservationHandler.request(new Reservation("sample", persons)))).build();
    }
}
