# Firestore schema

The app uses Cloud Firestore as the shared source of truth for orders,
customer container counts, station metrics, and delivery photos. Order queries
are managed by `OrderRepository`; screens use `AppStore`.

## `orders/{orderId}`

The document ID is the human-readable order number, such as `AG-0001`.

| Field | Type | Meaning |
| --- | --- | --- |
| `id` | string | Same value as the document ID. |
| `customerUid` | string | Firebase Auth UID of the customer. |
| `customerName`, `phone`, `address` | string | Customer/contact and delivery snapshots. |
| `productIndex` | integer | Index into the app's product catalogue. |
| `quantity` | integer | Number of 5-gallon containers. |
| `unitPrice`, `deliveryFee` | integer | Price snapshots captured when ordering. |
| `payment` | string | `cash` or `gcash`. |
| `schedule` | string | Human-readable selected day and delivery slot. |
| `scheduledStart` | Timestamp, optional | Machine-readable start of the selected slot. |
| `createdAt` | Timestamp | Order creation time. |
| `status` | string | `pending`, `accepted`, `preparing`, `outForDelivery`, `delivered`, or `cancelled`. |
| `riderUid`, `rider` | string, optional | Assigned rider UID and display-name snapshot. |
| `notes` | string | Delivery instructions. |
| `timeline` | map | Status names mapped to their Timestamp. |
| `proof` | map, optional | `receivedBy`, `deliveredAt`, `cashCollected`, `gallonsReturned`, `note`, and `hasPhoto`. |
| `lat`, `lng` | number, optional | Legacy delivery/profile coordinates, when available. |
| `deliveryLocation` | GeoPoint, optional | Precise customer delivery pin. |
| `riderLocation` | map, optional | Rider location update allowed by the proposed rules. |

The app subscribes customers and riders to their own orders and owners to the
latest 300 orders. The proposed rules currently allow any signed-in user to
read an order. Customers create their own pending orders and may cancel pending
orders; owners manage lifecycle transitions and assignments; assigned riders
can start or complete deliveries.
`scheduledStart` is optional so existing documents remain readable; urgency
sorting falls back to `createdAt`.

## `liveLocations/{orderId}`

| Field | Type | Meaning |
| --- | --- | --- |
| `riderUid` | string | Rider who is sharing the location. |
| `location` | GeoPoint | Latest foreground rider position. |
| `updatedAt` | server Timestamp | Latest write time. |
| `accuracy` | number, optional | Geolocator position accuracy in meters. |

The document exists only while its order is `outForDelivery`. Riders delete it
after completion/cancellation and on logout.

## `proofs/{orderId}`

| Field | Type | Meaning |
| --- | --- | --- |
| `orderId` | string | Matching order ID. |
| `data` | string | Base64-encoded JPEG bytes. |
| `createdAt` | Timestamp | Upload time. |

The photo is stored here, never in the order document. The assigned rider
writes the proof; the order's customer, assigned rider, and owner can read it.
The client caches loaded photo bytes in memory for the current process.

## `counters/orders`

`next` is an integer used to allocate order numbers transactionally. When the
document is missing, allocation starts at 1 (`AG-0001`) and stores 2 as the
next value. Subsequent successful order transactions increase it by exactly
one. Under the proposed rules, customers read and increment this counter;
deletion is denied.

## `customers/{customerUid}`

| Field | Type | Meaning |
| --- | --- | --- |
| `name`, `phone`, `address` | string | Customer profile snapshot. |
| `orders` | integer | Completed-order count. |
| `balance` | integer | Existing customer balance. |
| `gallons` | integer | Empty 5-gallon containers currently recorded with the customer. |
| `lat`, `lng` | number, optional | Customer location. |
| `lastDeliveredOrderId` | string, migration helper | Links a rider's atomic delivery-stat update to the order in `getAfter` security-rule checks. |

Customers and owners can read customer records. A customer can maintain their
own contact fields; owners manage records; assigned riders can only update
delivery counters atomically with the delivered order.

## `stats/station`

| Field | Type | Meaning |
| --- | --- | --- |
| `totalContainers` | integer | Station container inventory. |
| `withCustomers` | integer | Containers currently recorded with customers. |
| `returnedToday` | integer | Containers returned today. |
| `notReturned` | integer | Existing station report metric. |
| `lastDeliveredOrderId` | string, migration helper | Links atomic rider updates to the delivered order for security-rule checks. |

Owners read and maintain station metrics. Assigned riders can only update
`withCustomers` and `returnedToday` atomically with the delivered order and
customer updates. Under the proposed rules, other signed-in users cannot read
this document.

## `users/{uid}`

Stores profile and role data used by authentication, staff, and rider screens.
All signed-in users can read user profiles; users edit their permitted own
fields, and owners create and maintain rider accounts. Riders cannot change
their role, active state, or capacity. Field availability is optional for
older profiles.

| Field | Type | Meaning |
| --- | --- | --- |
| `uid`, `name`, `email`, `phone`, `address` | string | Account identity and contact information. `uid` matches the document ID. |
| `role` | string | `customer`, `owner`, or `rider`. |
| `createdAt` | ISO-8601 string | Profile creation time. |
| `fcmToken` | string, optional | Device notification token. |
| `lat`, `lng` | number, optional | Current/default profile coordinates. |
| `active` | boolean | Whether the account is active. |
| `onDuty` | boolean | Rider availability, editable by the rider. |
| `vehicleType` | string, optional | `motorcycle`, `tricycle`, `bicycle`, `van`, or `other`. |
| `vehicleLabel` | string, optional | Vehicle description, editable by the rider or owner. |
| `vehicle` | string, legacy optional | Older vehicle description, read as a fallback. |
| `plateNumber` | string, optional | Rider-entered plate number. |
| `capacityGallons` | integer, optional | Owner-set maximum containers per trip; riders cannot edit it. |
| `emergencyContactName`, `emergencyContactPhone` | string, optional | Rider emergency contact. |
| `defaultPayment` | string | Customer's default payment method. |
| `gcashNumber` | string, optional | Customer's GCash number. |
| `preferences` | map, optional | Notification flags: `orderUpdates` and `promotions`. |

## `users/{uid}/addresses/{addressId}`

Customers read and write only their own saved addresses.

| Field | Type | Meaning |
| --- | --- | --- |
| `label`, `address` | string | User-facing label and delivery address. |
| `isDefault` | boolean | Whether it is the user's default address. |
| `createdAt` | Timestamp | Creation time. |
| `latitude`, `longitude` | number, optional | Address coordinates. |

## `settings/station`

All signed-in app users read the station settings; only owners write them.

| Field | Type | Meaning |
| --- | --- | --- |
| `name`, `address`, `phone`, `email` | string | Station contact details. |
| `hours` | map | Weekday keys (`mon`-`sun`) mapped to `open`, `close`, and `closed`. |
| `products` | list | Catalogue-indexed entries with `price` and `available`. |
| `deliveryFee` | integer | Standard delivery fee. |
| `freeDeliveryMinGallons` | integer | Quantity threshold for free delivery. |
| `latitude`, `longitude` | number, optional | Station pin coordinates. |

The checked-in security file is a proposal only:
[`firestore.rules.proposed`](../firestore.rules.proposed). Deploying or testing
it against a Firebase project is a separate operator action.
