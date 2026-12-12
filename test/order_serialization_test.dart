import 'package:flutter_test/flutter_test.dart';

import 'package:aquago/models/order.dart';
import 'package:aquago/models/product.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Order;

void main() {
  group('Order Firestore mapping', () {
    test('round trips the current schema including timeline and proof', () {
      final createdAt = DateTime(2026, 4, 12, 9);
      final deliveredAt = DateTime(2026, 4, 12, 11);
      final order =
          Order(
              id: 'AG-0042',
              customerId: 'customer-1',
              customerName: 'Customer One',
              phone: '09171234567',
              address: '12 Sample Street',
              product: kProducts.first,
              quantity: 3,
              payment: PaymentMethod.cash,
              schedule: 'Today, 11:00 AM - 1:00 PM',
              createdAt: createdAt,
              scheduledStart: DateTime(2026, 4, 12, 11),
              status: OrderStatus.delivered,
              riderId: 'rider-1',
              rider: 'Rider One',
              unitPrice: 27,
              deliveryFee: 10,
              proof: DeliveryProof(
                photoPath: null,
                hasPhoto: true,
                receivedBy: 'Receiver',
                deliveredAt: deliveredAt,
                cashCollected: true,
                gallonsReturned: 2,
                note: 'Left at the door',
              ),
            )
            ..timeline[OrderStatus.pending] = createdAt
            ..timeline[OrderStatus.accepted] = createdAt.add(
              const Duration(minutes: 5),
            )
            ..timeline[OrderStatus.delivered] = deliveredAt;

      final restored = Order.fromMap(order.toMap());

      expect(restored.id, order.id);
      expect(restored.customerUid, order.customerUid);
      expect(restored.riderUid, order.riderUid);
      expect(restored.product.id, order.product.id);
      expect(restored.quantity, 3);
      expect(restored.unitPrice, 27);
      expect(restored.deliveryFee, 10);
      expect(restored.status, OrderStatus.delivered);
      expect(restored.scheduledStart, order.scheduledStart);
      expect(restored.timeline, order.timeline);
      expect(restored.proof?.receivedBy, 'Receiver');
      expect(restored.proof?.deliveredAt, deliveredAt);
      expect(restored.proof?.hasPhoto, isTrue);
      expect(restored.proof?.photoPath, isNull);
    });

    test('reads older JSON-shaped documents and snake-case status values', () {
      final createdAt = DateTime(2026, 4, 10, 8);
      final order = Order.fromMap({
        'id': 'AG-0008',
        'customerId': 'customer-old',
        'riderId': 'rider-old',
        'customerName': 'Old Customer',
        'phone': '09170000000',
        'address': 'Old address',
        'product': kProducts.first.toJson(),
        'quantity': 2,
        'payment': 'gcash',
        'schedule': 'Today',
        'createdAt': createdAt.toIso8601String(),
        'status': 'out_for_delivery',
        'timeline': {'pending': createdAt.toIso8601String()},
      });

      expect(order.customerUid, 'customer-old');
      expect(order.riderUid, 'rider-old');
      expect(order.status, OrderStatus.outForDelivery);
      expect(order.timeline[OrderStatus.pending], createdAt);
      expect(order.unitPrice, kProducts.first.price);
    });

    test('defaults absent optional fields for legacy documents', () {
      final order = Order.fromMap({
        'id': 'AG-0001',
        'customerName': 'Legacy Customer',
        'phone': '',
        'address': 'Legacy address',
        'productIndex': 0,
        'quantity': 1,
        'payment': 'cash',
        'schedule': 'Today',
      });

      expect(order.status, OrderStatus.pending);
      expect(order.customerUid, isNull);
      expect(order.riderUid, isNull);
      expect(order.rider, isNull);
      expect(order.proof, isNull);
      expect(order.timeline, isEmpty);
      expect(order.unitPrice, kProducts.first.price);
      expect(order.deliveryFee, kDeliveryFee);
    });

    test('round trips a deliveryLocation GeoPoint', () {
      final order = Order(
        id: 'AG-0043',
        customerName: 'Pinned Customer',
        phone: '',
        address: 'Pinned address',
        product: kProducts.first,
        quantity: 1,
        payment: PaymentMethod.cash,
        schedule: 'Today',
        createdAt: DateTime(2026, 4, 12),
        deliveryLat: 7.0731,
        deliveryLng: 125.6128,
      );

      final map = order.toMap();
      expect(map['deliveryLocation'], isA<GeoPoint>());
      final restored = Order.fromMap(map);
      expect(restored.hasDeliveryPin, isTrue);
      expect(restored.deliveryLat, 7.0731);
      expect(restored.deliveryLng, 125.6128);
    });

    test('orders without a pin remain valid', () {
      final order = Order(
        id: 'AG-0044',
        customerName: 'No Pin',
        phone: '',
        address: 'Address only',
        product: kProducts.first,
        quantity: 1,
        payment: PaymentMethod.cash,
        schedule: 'Today',
        createdAt: DateTime(2026, 4, 12),
      );

      final map = order.toMap();
      expect(map.containsKey('deliveryLocation'), isFalse);
      expect(Order.fromMap(map).hasDeliveryPin, isFalse);
    });
  });
}
