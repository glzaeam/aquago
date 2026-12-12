import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart' hide Order;

import '../models/customer.dart';
import '../models/order.dart';
import '../models/order_lifecycle.dart';
import '../models/product.dart';
import '../models/user_profile.dart';
import '../models/user_role.dart';

class OrderRepositoryException implements Exception {
  const OrderRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

class OrderRepository {
  OrderRepository();

  static final OrderRepository instance = OrderRepository();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  final Map<String, Future<Uint8List?>> _photoCache = {};

  void clearPhotoCache() => _photoCache.clear();

  String errorMessage(Object error) => error is FirebaseException
      ? _friendlyMessage(error)
      : error is OrderRepositoryException
      ? error.message
      : 'Could not sync orders. Try again.';

  Stream<List<Order>> watchOrders(UserProfile user) {
    Query<Map<String, dynamic>> query = _db.collection('orders');
    switch (user.role) {
      case UserRole.customer:
        query = query.where('customerUid', isEqualTo: user.uid);
        break;
      case UserRole.rider:
        query = query.where('riderUid', isEqualTo: user.uid);
        break;
      case UserRole.owner:
        query = query.orderBy('createdAt', descending: true).limit(300);
        break;
    }

    return query.snapshots().map((snapshot) {
      final orders = snapshot.docs
          .map(
            (document) => Order.fromMap({
              ..._normalizeMap(document.data()),
              'id': document.id,
            }),
          )
          .toList();
      orders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return orders;
    });
  }

  Stream<List<Customer>> watchCustomers() => _db
      .collection('customers')
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((document) => Customer.fromMap(document.id, document.data()))
            .toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
      );

  Stream<Map<String, dynamic>?> watchStationStats() => _db
      .collection('stats')
      .doc('station')
      .snapshots()
      .map((snapshot) {
        final data = snapshot.data();
        return data == null ? null : _normalizeMap(data);
      });

  Stream<Map<String, dynamic>?> watchLiveLocation(String orderId) =>
      _db.collection('liveLocations').doc(orderId).snapshots().map((snapshot) {
        final data = snapshot.data();
        return data == null ? null : _normalizeMap(data);
      });

  Stream<List<Map<String, dynamic>>> watchLiveLocations() =>
      _db.collection('liveLocations').snapshots().map(
            (snapshot) => snapshot.docs
                .map((document) => _normalizeMap({
                      ...document.data(),
                      'orderId': document.id,
                    }))
                .toList(growable: false),
          );

  Future<void> updateLiveLocation({
    required String orderId,
    required String riderUid,
    required double latitude,
    required double longitude,
    double? accuracy,
  }) async {
    await _db.collection('liveLocations').doc(orderId).set({
      'riderUid': riderUid,
      'location': GeoPoint(latitude, longitude),
      'updatedAt': FieldValue.serverTimestamp(),
      ...accuracy == null ? const <String, dynamic>{} : {'accuracy': accuracy},
    }, SetOptions(merge: true));
  }

  Future<void> deleteLiveLocation(String orderId) async {
    await _db.collection('liveLocations').doc(orderId).delete();
  }

  Future<Order> createOrder({
    required UserProfile user,
    required Product product,
    required int quantity,
    required String address,
    required String schedule,
    required PaymentMethod payment,
    required int unitPrice,
    required int deliveryFee,
    DateTime? scheduledStart,
    double? deliveryLat,
    double? deliveryLng,
  }) => _withFriendlyErrors(() async {
    _requireRole(user, UserRole.customer);
    if (quantity < 1 || address.trim().isEmpty) {
      throw const LifecycleException(
        'Enter a delivery address and a valid quantity.',
      );
    }

    final counters = _db.collection('counters').doc('orders');
    late Order created;
    await _db.runTransaction((transaction) async {
      final counterSnapshot = await transaction.get(counters);
      final next = counterSnapshot.exists
          ? ((counterSnapshot.data()?['next'] as num?)?.toInt() ?? 1)
          : 1;
      final id = 'AG-${next.toString().padLeft(4, '0')}';
      final now = DateTime.now();
      created = Order(
        id: id,
        customerId: user.uid,
        customerName: user.name,
        phone: user.phone,
        address: address.trim(),
        product: product,
        quantity: quantity,
        unitPrice: unitPrice,
        deliveryFee: deliveryFee,
        payment: payment,
        schedule: schedule,
        scheduledStart: scheduledStart,
        createdAt: now,
        deliveryLat: deliveryLat,
        deliveryLng: deliveryLng,
      )..timeline[OrderStatus.pending] = now;

      transaction.set(counters, {'next': next + 1}, SetOptions(merge: true));
      transaction.set(_db.collection('orders').doc(id), created.toMap());
    });
    return created;
  });

  Future<void> changeStatus({
    required UserProfile user,
    required Order order,
    required OrderStatus to,
  }) => _withFriendlyErrors(() async {
    final reference = _db.collection('orders').doc(order.id);
    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      final fresh = _freshOrder(snapshot);
      _validateTransition(fresh, to, user);
      transaction.update(reference, {
        'status': to.name,
        'timeline.${to.name}': DateTime.now(),
      });
    });
  });

  Future<UserProfile> assignRider({
    required UserProfile user,
    required Order order,
    required String riderUid,
  }) => _withFriendlyErrors(() async {
    _requireRole(user, UserRole.owner);
    final orderReference = _db.collection('orders').doc(order.id);
    final riderReference = _db.collection('users').doc(riderUid);
    return _db.runTransaction((transaction) async {
      final orderSnapshot = await transaction.get(orderReference);
      final riderSnapshot = await transaction.get(riderReference);
      final fresh = _freshOrder(orderSnapshot);
      if (!riderSnapshot.exists || riderSnapshot.data() == null) {
        throw const LifecycleException('Choose an active rider account.');
      }
      final rider = UserProfile.fromJson({
        ...riderSnapshot.data()!,
        'uid': riderSnapshot.id,
      });
      if (!OrderLifecycle.canAssignRider(fresh, user, rider: rider)) {
        throw const LifecycleException(
          'Choose an active rider account and assign it while the order is accepted or preparing.',
        );
      }
      transaction.update(orderReference, {
        'riderUid': rider.uid,
        'rider': rider.name,
      });
      return rider;
    });
  });

  Future<void> cancelOrder({
    required UserProfile user,
    required Order order,
  }) => changeStatus(user: user, order: order, to: OrderStatus.cancelled);

  Future<void> deliver({
    required UserProfile user,
    required Order order,
    required DeliveryProof proof,
    required Uint8List? photoBytes,
  }) => _withFriendlyErrors(() async {
    if (photoBytes != null && photoBytes.lengthInBytes > 700 * 1024) {
      throw const OrderRepositoryException(
        'The delivery photo is too large. Retake it and try again.',
      );
    }

    final orderReference = _db.collection('orders').doc(order.id);
    final photoReference = _db.collection('proofs').doc(order.id);
    final stationReference = _db.collection('stats').doc('station');
    await _db.runTransaction((transaction) async {
      final orderSnapshot = await transaction.get(orderReference);
      final fresh = _freshOrder(orderSnapshot);
      final customerUid = fresh.customerId;
      if (customerUid == null || customerUid.isEmpty) {
        throw const LifecycleException('This order has no customer profile.');
      }
      final customerReference = _db.collection('customers').doc(customerUid);
      final savedProof = DeliveryProof(
        photoPath: null,
        hasPhoto: photoBytes != null,
        receivedBy: proof.receivedBy.trim(),
        deliveredAt: proof.deliveredAt,
        cashCollected: proof.cashCollected,
        gallonsReturned: proof.gallonsReturned,
        note: proof.note.trim(),
      );
      _validateTransition(fresh, OrderStatus.delivered, user, proof: savedProof);

      final now = DateTime.now();
      if (photoBytes == null) {
        throw const LifecycleException(
          'Add a delivery photo before completing the delivery.',
        );
      }
      transaction.set(photoReference, {
        'orderId': order.id,
        'data': base64Encode(photoBytes),
        'createdAt': now,
      });
      transaction.update(orderReference, {
        'status': OrderStatus.delivered.name,
        'timeline.${OrderStatus.delivered.name}': now,
        'proof': savedProof.toMap(),
      });
      transaction.set(
        customerReference,
        {
          'orders': FieldValue.increment(1),
          'gallons': FieldValue.increment(-savedProof.gallonsReturned),
          'lastDeliveredOrderId': order.id,
        },
        SetOptions(merge: true),
      );
      transaction.set(
        stationReference,
        {
          'withCustomers': FieldValue.increment(-savedProof.gallonsReturned),
          'returnedToday': FieldValue.increment(savedProof.gallonsReturned),
          'lastDeliveredOrderId': order.id,
        },
        SetOptions(merge: true),
      );
    });
    _photoCache.remove(order.id);
  });

  Future<Map<String, String>> startTrip({
    required UserProfile user,
    required List<Order> orders,
  }) async {
    _requireRole(user, UserRole.rider);
    final skipped = <String, String>{};
    for (final order in orders) {
      try {
        await changeStatus(
          user: user,
          order: order,
          to: OrderStatus.outForDelivery,
        );
      } on LifecycleException catch (error) {
        skipped[order.id] = error.message;
      } on OrderRepositoryException catch (error) {
        skipped[order.id] = error.message;
      }
    }
    return skipped;
  }

  Future<Uint8List?> loadProofPhoto(String orderId) async {
    final cached = _photoCache[orderId];
    if (cached != null) return cached;

    final future = _fetchProofPhoto(orderId);
    _photoCache[orderId] = future;
    try {
      return await future;
    } catch (error) {
      _photoCache.remove(orderId);
      rethrow;
    }
  }

  Future<Uint8List?> _fetchProofPhoto(String orderId) async {
    try {
      final snapshot = await _db.collection('proofs').doc(orderId).get();
      final encoded = snapshot.data()?['data'] as String?;
      return encoded == null ? null : Uint8List.fromList(base64Decode(encoded));
    } on FirebaseException catch (error) {
      throw OrderRepositoryException(_friendlyMessage(error));
    } on FormatException {
      throw const OrderRepositoryException(
        'The stored delivery photo could not be read.',
      );
    }
  }

  Future<void> recordGallons({
    required UserProfile user,
    required Customer customer,
    required int delivered,
    required int returned,
  }) => _withFriendlyErrors(() async {
    _requireRole(user, UserRole.owner);
    if (delivered < 0 || returned < 0 || customer.id.isEmpty) {
      throw const LifecycleException('Enter a valid gallon count.');
    }
    final customerReference = _db.collection('customers').doc(customer.id);
    final stationReference = _db.collection('stats').doc('station');
    await _db.runTransaction((transaction) async {
      final customerSnapshot = await transaction.get(customerReference);
      final stationSnapshot = await transaction.get(stationReference);
      final currentGallons =
          (customerSnapshot.data()?['gallons'] as num?)?.toInt() ?? 0;
      final stationData = stationSnapshot.data();
      final currentWithCustomers =
          (stationData?['withCustomers'] as num?)?.toInt() ?? 0;
      final totalContainers =
          (stationData?['totalContainers'] as num?)?.toInt() ?? 0;
      final nextGallons =
          (currentGallons + delivered - returned).clamp(0, 999).toInt();
      final nextWithCustomers = totalContainers > 0
          ? (currentWithCustomers + delivered - returned)
                .clamp(0, totalContainers)
                .toInt()
          : (currentWithCustomers + delivered - returned)
                .clamp(0, 999999)
                .toInt();

      transaction.set(
        customerReference,
        {'gallons': nextGallons},
        SetOptions(merge: true),
      );
      transaction.set(
        stationReference,
        {
          'withCustomers': nextWithCustomers,
          'returnedToday': FieldValue.increment(returned),
        },
        SetOptions(merge: true),
      );
    });
  });

  Order _freshOrder(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    if (!snapshot.exists || snapshot.data() == null) {
      throw const LifecycleException('This order no longer exists.');
    }
    return Order.fromMap({
      ..._normalizeMap(snapshot.data()!),
      'id': snapshot.id,
    });
  }

  void _validateTransition(
    Order fresh,
    OrderStatus to,
    UserProfile user, {
    DeliveryProof? proof,
  }) {
    final reason = OrderLifecycle.blockReason(
      order: fresh,
      to: to,
      user: user,
      proof: proof,
    );
    if (reason != null) throw LifecycleException(reason);
  }

  void _requireRole(UserProfile user, UserRole role) {
    if (user.uid.isEmpty || user.role != role) {
      throw const LifecycleException('You are not allowed to perform this action.');
    }
  }

  Future<T> _withFriendlyErrors<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on LifecycleException {
      rethrow;
    } on OrderRepositoryException {
      rethrow;
    } on FirebaseException catch (error) {
      throw OrderRepositoryException(_friendlyMessage(error));
    }
  }

  String _friendlyMessage(FirebaseException error) => switch (error.code) {
    'permission-denied' => 'Not allowed. Check the Firestore rules.',
    'unavailable' || 'network-request-failed' =>
      'No internet connection. Try again.',
    _ => 'Could not sync orders. Try again.',
  };
}

Map<String, dynamic> _normalizeMap(Map<String, dynamic> values) =>
    values.map((key, value) => MapEntry(key, _normalizeValue(value)));

dynamic _normalizeValue(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is Map<String, dynamic>) return _normalizeMap(value);
  if (value is List) return value.map(_normalizeValue).toList(growable: false);
  return value;
}
