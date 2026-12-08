import {html} from "hono/html";

// Planted: a literal mutation URL. It type-checks, so only check.sh (since tta 0.9 HtmxHonoConventionsTest) catches it.
export const planted = html`<form hx-post="/reservations"></form>`;
