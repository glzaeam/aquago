import 'package:cloud_firestore/cloud_firestore.dart';

import 'product.dart';

enum PaymentMethod { cash, gcash }

extension PaymentMethodX on PaymentMethod {
  String get label => this == PaymentMethod.cash ? 'Cash on delivery' : 'GCash';
  String get shortLabel => this == PaymentMethod.cash ? 'Cash' : 'GCash';

  String toJson() => this == PaymentMethod.cash ? 'cash' : 'gcash';

  static PaymentMethod fromJson(String? value) =>
      value == 'gcash' ? PaymentMethod.gcash : PaymentMethod.cash;
}

enum OrderStatus {
  pending,
  accepted,
  preparing,
  outForDelivery,
  delivered,
  cancelled,
}

extension OrderStatusX on OrderStatus {
  String get label => switch (this) {
    OrderStatus.pending => 'Pending',
    OrderStatus.accepted => 'Accepted',
    OrderStatus.preparing => 'Preparing',
    OrderStatus.outForDelivery => 'Out for delivery',
    OrderStatus.delivered => 'Delivered',
    OrderStatus.cancelled => 'Cancelled',
  };

  String toJson() => switch (this) {
    OrderStatus.pending => 'pending',
    OrderStatus.accepted => 'accepted',
    OrderStatus.preparing => 'preparing',
    OrderStatus.outForDelivery => 'out_for_delivery',
    OrderStatus.delivered => 'delivered',
    OrderStatus.cancelled => 'cancelled',
  };

  static OrderStatus fromJson(String? value) => switch (value) {
    'accepted' => OrderStatus.accepted,
    'preparing' => OrderStatus.preparing,
    'out_for_delivery' || 'outForDelivery' => OrderStatus.outForDelivery,
    'delivered' => OrderStatus.delivered,
    'cancelled' => OrderStatus.cancelled,
    _ => OrderStatus.pending,
  };
}

/// What the rider records when an order is handed over.
class DeliveryProof {
  const DeliveryProof({
    required this.photoPath,
    required this.receivedBy,
    required this.deliveredAt,
    required this.cashCollected,
    required this.gallonsReturned,
    this.note = '',
    this.hasPhoto = false,
  });

  /// Local file path before upload. Remote photos are loaded by order ID.
  final String? photoPath;
  final bool hasPhoto;
  final String receivedBy;
  final DateTime deliveredAt;
  final bool cashCollected;
  final int gallonsReturned;
  final String note;

  Map<String, dynamic> toJson() => {
    'photoPath': photoPath,
    'hasPhoto': hasPhoto || (photoPath != null && photoPath!.trim().isNotEmpty),
    'receivedBy': receivedBy,
    'deliveredAt': deliveredAt.toIso8601String(),
    'cashCollected': cashCollected,
    'gallonsReturned': gallonsReturned,
    'note': note,
  };

  Map<String, dynamic> toMap() => {
    'receivedBy': receivedBy,
    'deliveredAt': deliveredAt,
    'cashCollected': cashCollected,
    'gallonsReturned': gallonsReturned,
    'note': note,
    'hasPhoto': hasPhoto || (photoPath != null && photoPath!.trim().isNotEmpty),
  };

  factory DeliveryProof.fromMap(Map<String, dynamic> json) => DeliveryProof(
    photoPath: json['photoPath'] as String?,
    hasPhoto:
        (json['hasPhoto'] as bool?) ??
        (json['photoPath'] as String?)?.trim().isNotEmpty ??
        false,
    receivedBy: (json['receivedBy'] as String?) ?? '',
    deliveredAt: json['deliveredAt'] != null
        ? _dateTimeFromValue(json['deliveredAt']) ?? DateTime.now()
        : DateTime.now(),
    cashCollected: (json['cashCollected'] as bool?) ?? false,
    gallonsReturned: (json['gallonsReturned'] as num?)?.toInt() ?? 0,
    note: (json['note'] as String?) ?? '',
  );

  factory DeliveryProof.fromJson(Map<String, dynamic> json) =>
      DeliveryProof.fromMap(json);
}

class Order {
  Order({
    required this.id,
    required this.customerName,
    required this.phone,
    required this.address,
    required this.product,
    required this.quantity,
    required this.payment,
    required this.schedule,
    required this.createdAt,
    this.status = OrderStatus.pending,
    this.rider,
    this.notes = '',
    this.proof,
    this.scheduledStart,
    String? customerId,
    String? riderId,
    String? customerUid,
    String? riderUid,
    this.lat,
    this.lng,
    this.deliveryLat,
    this.deliveryLng,
    int? unitPrice,
    int? deliveryFee,
  }) : customerId = customerUid ?? customerId,
       riderId = riderUid ?? riderId,
       unitPrice = unitPrice ?? product.price,
       deliveryFee =
           deliveryFee ?? (quantity >= kFreeDeliveryGallons ? 0 : kDeliveryFee);

  final String id;
  String customerName;
  String phone;
  String address;
  Product product;
  int quantity;
  int deliveryFee;
  int unitPrice;
  PaymentMethod payment;
  String schedule;
  DateTime createdAt;
  DateTime? scheduledStart;
  String notes;

  /// Firebase Auth UID of the customer — used for Firestore security rules.
  String? customerId;

  /// Firebase Auth UID of the assigned rider.
  String? riderId;

  OrderStatus status;
  String? rider;
  DeliveryProof? proof;

  /// Geographic coordinates of the delivery address.
  double? lat;
  double? lng;
  double? deliveryLat;
  double? deliveryLng;

  bool get hasDeliveryPin =>
      deliveryLat != null && deliveryLng != null;

  /// Compatibility aliases for Firestore-style field names.
  String? get customerUid => customerId;
  set customerUid(String? value) => customerId = value;
  String? get riderUid => riderId;
  set riderUid(String? value) => riderId = value;

  /// When each status was reached (used by the tracking timeline).
  final Map<OrderStatus, DateTime> timeline = {};

  int get subtotal => unitPrice * quantity;
  int get total => subtotal + deliveryFee;
  String get itemLabel => '$quantity × ${product.name}';
  bool get isActive =>
      status != OrderStatus.delivered && status != OrderStatus.cancelled;

  void seedTimeline() {
    const offsets = {
      OrderStatus.pending: 0,
      OrderStatus.accepted: 2,
      OrderStatus.preparing: 8,
      OrderStatus.outForDelivery: 23,
      OrderStatus.delivered: 36,
    };
    for (final entry in offsets.entries) {
      final reached = status == OrderStatus.cancelled
          ? entry.key == OrderStatus.pending
          : entry.key.index <= status.index;
      if (reached) {
        timeline[entry.key] = createdAt.add(Duration(minutes: entry.value));
      }
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'customerName': customerName,
    'phone': phone,
    'address': address,
    'product': product.toJson(),
    'quantity': quantity,
    'deliveryFee': deliveryFee,
    'unitPrice': unitPrice,
    'payment': payment.toJson(),
    'schedule': schedule,
    'createdAt': createdAt.toIso8601String(),
    if (scheduledStart != null)
      'scheduledStart': scheduledStart!.toIso8601String(),
    'status': status.toJson(),
    'rider': rider,
    'riderId': riderId,
    'riderUid': riderId,
    'customerId': customerId,
    'customerUid': customerId,
    'notes': notes,
    'proof': proof?.toJson(),
    if (lat != null) 'lat': lat,
    if (lng != null) 'lng': lng,
    if (deliveryLat != null) 'deliveryLat': deliveryLat,
    if (deliveryLng != null) 'deliveryLng': deliveryLng,
    'timeline': timeline.map(
      (k, v) => MapEntry(k.toJson(), v.toIso8601String()),
    ),
  };

  Map<String, dynamic> toMap() => {
    'id': id,
    'customerUid': customerId,
    'customerName': customerName,
    'phone': phone,
    'address': address,
    'productIndex': kProducts.indexWhere((item) => item.id == product.id),
    'quantity': quantity,
    'unitPrice': unitPrice,
    'deliveryFee': deliveryFee,
    'payment': payment.toJson(),
    'schedule': schedule,
    if (scheduledStart != null) 'scheduledStart': scheduledStart,
    'createdAt': createdAt,
    'status': status.name,
    'riderUid': riderId,
    'rider': rider,
    'notes': notes,
    'timeline': timeline.map(
      (key, value) => MapEntry(key.name, value),
    ),
    if (proof != null) 'proof': proof!.toMap(),
    if (lat != null) 'lat': lat,
    if (lng != null) 'lng': lng,
    if (deliveryLat != null && deliveryLng != null)
      'deliveryLocation': GeoPoint(deliveryLat!, deliveryLng!),
  };

  factory Order.fromJson(Map<String, dynamic> json) => Order.fromMap(json);

  factory Order.fromMap(Map<String, dynamic> json) {
    final oldProduct = json['product'] as Map<String, dynamic>?;
    final productIndex = (json['productIndex'] as num?)?.toInt();
    final product = productIndex != null &&
            productIndex >= 0 &&
            productIndex < kProducts.length
        ? kProducts[productIndex]
        : Product.fromJson(oldProduct ?? const {});
    final quantity = (json['quantity'] as num?)?.toInt() ?? 1;
    final deliveryLocation = json['deliveryLocation'];
    final deliveryGeo = deliveryLocation is GeoPoint ? deliveryLocation : null;
    final order = Order(
      id: (json['id'] as String?) ?? '',
      customerName: (json['customerName'] as String?) ?? '',
      phone: (json['phone'] as String?) ?? '',
      address: (json['address'] as String?) ?? '',
      product: product,
      quantity: quantity,
      payment: PaymentMethodX.fromJson(json['payment'] as String?),
      schedule: (json['schedule'] as String?) ?? '',
      createdAt: _dateTimeFromValue(json['createdAt']) ?? DateTime.now(),
      scheduledStart: _dateTimeFromValue(json['scheduledStart']),
      status: OrderStatusX.fromJson(json['status'] as String?),
      rider: json['rider'] as String?,
      riderId: (json['riderId'] as String?) ?? (json['riderUid'] as String?),
      customerId:
          (json['customerId'] as String?) ?? (json['customerUid'] as String?),
      notes: (json['notes'] as String?) ?? '',
      proof: json['proof'] != null
          ? DeliveryProof.fromMap(json['proof'] as Map<String, dynamic>)
          : null,
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      deliveryLat: deliveryGeo?.latitude ??
          (json['deliveryLat'] as num?)?.toDouble() ??
          (json['lat'] as num?)?.toDouble(),
      deliveryLng: deliveryGeo?.longitude ??
          (json['deliveryLng'] as num?)?.toDouble() ??
          (json['lng'] as num?)?.toDouble(),
      unitPrice: (json['unitPrice'] as num?)?.toInt() ?? product.price,
      deliveryFee: (json['deliveryFee'] as num?)?.toInt(),
    );

    final timelineMap = json['timeline'] as Map<String, dynamic>?;
    if (timelineMap != null) {
      for (final entry in timelineMap.entries) {
        final status = OrderStatusX.fromJson(entry.key);
        final time = _dateTimeFromValue(entry.value);
        if (time != null) order.timeline[status] = time;
      }
    }

    return order;
  }

  void updateFrom(Order other) {
    if (id != other.id) {
      throw ArgumentError.value(other.id, 'other.id', 'Order IDs must match.');
    }
    customerName = other.customerName;
    phone = other.phone;
    address = other.address;
    product = other.product;
    quantity = other.quantity;
    deliveryFee = other.deliveryFee;
    unitPrice = other.unitPrice;
    payment = other.payment;
    schedule = other.schedule;
    createdAt = other.createdAt;
    scheduledStart = other.scheduledStart;
    notes = other.notes;
    customerId = other.customerId;
    riderId = other.riderId;
    status = other.status;
    rider = other.rider;
    proof = other.proof;
    lat = other.lat;
    lng = other.lng;
    deliveryLat = other.deliveryLat;
    deliveryLng = other.deliveryLng;
    timeline
      ..clear()
      ..addAll(other.timeline);
  }
}

DateTime? _dateTimeFromValue(dynamic value) {
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}
