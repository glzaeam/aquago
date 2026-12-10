# AquaGo maps

AquaGo uses `flutter_map` with OpenStreetMap tiles. No Google Maps SDK, API key,
or Google Maps package is used. Tile configuration is centralized in
`lib/core/map/map_config.dart`; change `tileUrlTemplate`, attribution, and limits
there to swap providers. The app sets the user agent to `ph.aquago.app`.

## Location and privacy

- Customers may pin an optional delivery location while placing an order or
  editing a saved address.
- Riders navigate to that pin or search the typed address when no pin exists.
- Live rider location is shared only while assigned orders are
  `outForDelivery`.
- Updates are written at most every 15 seconds and only after at least 25 meters
  of movement. Customers and owners treat locations older than 5 minutes as
  unavailable.
- Live locations are isolated in `liveLocations/{orderId}` so order listeners
  do not receive every location update.

## Permissions and limits

Android requires foreground fine/coarse location permissions and
`INTERNET`. Location tracking is foreground only; there is no background
tracking service or offline tile download. Tile use is limited to normal
interactive map views with zoom 5-19.

Each live update is one Firestore document write. With an active rider moving
continuously, the maximum is roughly four writes per order per minute. Multiple
out-for-delivery orders update the same rider location and cost one write per
order each allowed update. No prefetch or bulk tile download is performed.
