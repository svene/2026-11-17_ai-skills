package org.acme.shop.feature.reservation;

import jakarta.inject.Inject;
import jakarta.ws.rs.POST;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.QueryParam;
import jakarta.ws.rs.core.Response;

/** Adds a sample reservation for a demo, e.g. POST /api/reservations/sample?persons=4. */
@Path("/api/reservations/sample")
public class ReservationSampleReceiver {

    @Inject
    ReservationHandler reservationHandler;

    @POST
    public Response addSample(@QueryParam("persons") int persons) {
        return Response.ok(reservationHandler.accept(new Reservation("sample", persons))).build();
    }
}
