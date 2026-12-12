import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/customer.dart';
import '../models/order.dart';
import '../models/order_lifecycle.dart';
import '../models/product.dart';
import '../models/settings_validators.dart';
import '../models/user_profile.dart';
import '../models/user_role.dart';
import '../services/order_repository.dart';
import '../services/station_settings_service.dart';

class AppStore extends ChangeNotifier {
  AppStore({OrderRepository? repository})
    : _repository = repository ?? OrderRepository.instance;

  static final AppStore instance = AppStore();

  final OrderRepository _repository;
  final Map<String, Order> _ordersById = {};
  final List<Customer> customers = [];
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  UserProfile? currentUserProfile;
  int _sessionGeneration = 0;

  bool ordersReady = false;
  String? ordersError;
  bool customersReady = false;
  String? customersError;
  bool statsReady = false;
  String? statsError;

  int totalContainers = 0;
  int withCustomers = 0;
  int returnedToday = 0;
  int notReturned = 0;

  int get availableContainers => totalContainers - withCustomers;
  List<Order> get orders {
    final result = _ordersById.values.toList();
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  int get salesToday => orders
      .where(
        (order) =>
            order.status == OrderStatus.delivered &&
            _isToday(order.proof?.deliveredAt ?? order.createdAt),
      )
      .fold<int>(0, (total, order) => total + order.total);

  int get ordersToday =>
      orders.where((order) => _isToday(order.createdAt)).length;

  int get deliveredToday => orders
      .where(
        (order) =>
            order.status == OrderStatus.delivered &&
            _isToday(order.proof?.deliveredAt ?? order.createdAt),
      )
      .length;

  int get pendingCount =>
      orders.where((order) => order.status == OrderStatus.pending).length;

  List<Order> get myOrders {
    final uid = currentUserProfile?.uid;
    final result = orders
        .where((order) => uid != null && order.customerId == uid)
        .toList();
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  Order? get currentOrder {
    final list = myOrders;
    for (final order in list) {
      if (order.isActive) return order;
    }
    return list.isEmpty ? null : list.first;
  }

  List<Order> get activeOrders =>
      orders.where((order) => order.isActive).toList();

  List<Order> get riderOrders {
    final uid = currentUserProfile?.uid;
    if (uid == null || uid.isEmpty) return [];
    return orders
        .where((order) => order.riderId == uid && order.isActive)
        .toList();
  }

  List<Order> get riderHistory {
    final uid = currentUserProfile?.uid;
    if (uid == null || uid.isEmpty) return [];
    final result = orders
        .where(
          (order) =>
              order.riderId == uid && order.status == OrderStatus.delivered,
        )
        .toList();
    result.sort(
      (a, b) => (b.proof?.deliveredAt ?? b.createdAt).compareTo(
        a.proof?.deliveredAt ?? a.createdAt,
      ),
    );
    return result;
  }

  int get riderCompleted => riderHistory
      .where((order) => _isToday(order.proof?.deliveredAt ?? order.createdAt))
      .length;

  int get riderCashToCollect => riderOrders
      .where((order) => order.payment == PaymentMethod.cash)
      .fold<int>(0, (total, order) => total + order.total);

  Future<void> start(UserProfile user, {bool force = false}) async {
    final current = currentUserProfile;
    if (!force &&
        current?.uid == user.uid &&
        current?.role == user.role &&
        _subscriptions.isNotEmpty) {
      currentUserProfile = user;
      notifyListeners();
      return;
    }

    final generation = ++_sessionGeneration;
    final oldSubscriptions = List<StreamSubscription<dynamic>>.from(
      _subscriptions,
    );
    _subscriptions.clear();
    _clearSessionData();
    _repository.clearPhotoCache();
    currentUserProfile = user;
    notifyListeners();

    await Future.wait(
      oldSubscriptions.map((subscription) => subscription.cancel()),
    );
    if (generation != _sessionGeneration) return;

    _subscriptions.add(
      _repository
          .watchOrders(user)
          .listen(
            (incoming) {
              if (generation != _sessionGeneration) return;
              _mergeOrders(incoming);
              ordersReady = true;
              ordersError = null;
              notifyListeners();
            },
            onError: (Object error) {
              if (generation != _sessionGeneration) return;
              ordersError = _messageFor(error);
              notifyListeners();
            },
          ),
    );

    if (user.role == UserRole.owner) {
      _subscriptions.add(
        _repository.watchCustomers().listen(
          (incoming) {
            if (generation != _sessionGeneration) return;
            _mergeCustomers(incoming);
            customersReady = true;
            customersError = null;
            notifyListeners();
          },
          onError: (Object error) {
            if (generation != _sessionGeneration) return;
            customersError = _messageFor(error);
            notifyListeners();
          },
        ),
      );
      _subscriptions.add(
        _repository.watchStationStats().listen(
          (stats) {
            if (generation != _sessionGeneration) return;
            totalContainers = _intValue(stats?['totalContainers']);
            withCustomers = _intValue(stats?['withCustomers']);
            returnedToday = _intValue(stats?['returnedToday']);
            notReturned = _intValue(stats?['notReturned']);
            statsReady = true;
            statsError = null;
            notifyListeners();
          },
          onError: (Object error) {
            if (generation != _sessionGeneration) return;
            statsError = _messageFor(error);
            notifyListeners();
          },
        ),
      );
    }
  }

  Future<void> stop() async {
    ++_sessionGeneration;
    final oldSubscriptions = List<StreamSubscription<dynamic>>.from(
      _subscriptions,
    );
    _subscriptions.clear();
    _clearSessionData();
    _repository.clearPhotoCache();
    currentUserProfile = null;
    notifyListeners();
    await Future.wait(
      oldSubscriptions.map((subscription) => subscription.cancel()),
    );
  }

  void setCurrentUserProfile(UserProfile? profile) {
    if (profile == null) {
      unawaited(stop());
      return;
    }
    if (currentUserProfile?.uid == profile.uid &&
        currentUserProfile?.role == profile.role) {
      currentUserProfile = profile;
      notifyListeners();
      return;
    }
    unawaited(start(profile));
  }

  Future<void> retryOrders() async {
    final user = currentUserProfile;
    if (user != null) await start(user, force: true);
  }

  Future<Order> placeOrder({
    required Product product,
    required int quantity,
    required String address,
    required String schedule,
    required PaymentMethod payment,
    DateTime? scheduledStart,
    double? deliveryLat,
    double? deliveryLng,
  }) async {
    final user = _requireUser();
    final settings = StationSettingsService.instance.settings;
    final index = kProducts.indexWhere((item) => item.id == product.id);
    final stationProduct = index >= 0 && index < settings.products.length
        ? settings.products[index]
        : null;
    if (stationProduct != null && !stationProduct.available) {
      throw const LifecycleException('This product is unavailable.');
    }
    final snappedProduct = stationProduct == null
        ? product
        : product.copyWith(price: stationProduct.price);
    final snappedFee = calculateDeliveryFee(
      quantity: quantity,
      deliveryFee: settings.deliveryFee,
      freeDeliveryMinGallons: settings.freeDeliveryMinGallons,
    );
    final order = await _repository.createOrder(
      user: user,
      product: snappedProduct,
      quantity: quantity,
      address: address,
      schedule: schedule,
      payment: payment,
      unitPrice: snappedProduct.price,
      deliveryFee: snappedFee,
      scheduledStart: scheduledStart,
      deliveryLat: deliveryLat,
      deliveryLng: deliveryLng,
    );
    final streamedOrder = _ordersById[order.id];
    if (streamedOrder == null) {
      _ordersById[order.id] = order;
    }
    notifyListeners();
    return streamedOrder ?? order;
  }

  Future<void> setStatus(Order order, OrderStatus status) async {
    await _repository.changeStatus(
      user: _requireUser(),
      order: order,
      to: status,
    );
    order.status = status;
    order.timeline[status] = DateTime.now();
    notifyListeners();
  }

  Future<void> cancelOrder(Order order) =>
      setStatus(order, OrderStatus.cancelled);

  Future<void> assignRider(Order order, String riderUid) async {
    final rider = await _repository.assignRider(
      user: _requireUser(),
      order: order,
      riderUid: riderUid,
    );
    order.riderId = rider.uid;
    order.rider = rider.name;
    notifyListeners();
  }

  Future<void> deliver(
    Order order,
    DeliveryProof proof, {
    required Uint8List? photoBytes,
  }) async {
    await _repository.deliver(
      user: _requireUser(),
      order: order,
      proof: proof,
      photoBytes: photoBytes,
    );
    order.status = OrderStatus.delivered;
    order.proof = DeliveryProof(
      photoPath: null,
      hasPhoto: photoBytes != null,
      receivedBy: proof.receivedBy.trim(),
      deliveredAt: proof.deliveredAt,
      cashCollected: proof.cashCollected,
      gallonsReturned: proof.gallonsReturned,
      note: proof.note.trim(),
    );
    order.timeline[OrderStatus.delivered] = DateTime.now();
    notifyListeners();
  }

  Future<Map<String, String>> startTrip(List<Order> orders) async {
    final skipped = await _repository.startTrip(
      user: _requireUser(),
      orders: orders,
    );
    final startedAt = DateTime.now();
    for (final order in orders) {
      if (!skipped.containsKey(order.id)) {
        order.status = OrderStatus.outForDelivery;
        order.timeline[OrderStatus.outForDelivery] = startedAt;
      }
    }
    notifyListeners();
    return skipped;
  }

  Future<void> recordGallons(
    Customer customer, {
    int delivered = 0,
    int returned = 0,
  }) => _repository.recordGallons(
    user: _requireUser(),
    customer: customer,
    delivered: delivered,
    returned: returned,
  );

  UserProfile _requireUser() {
    final user = currentUserProfile;
    if (user == null) {
      throw const LifecycleException('Sign in before updating this order.');
    }
    return user;
  }

  void _mergeOrders(List<Order> incoming) {
    final nextIds = <String>{};
    for (final order in incoming) {
      nextIds.add(order.id);
      final existing = _ordersById[order.id];
      if (existing == null) {
        _ordersById[order.id] = order;
      } else {
        existing.updateFrom(order);
      }
    }
    _ordersById.removeWhere((id, _) => !nextIds.contains(id));
  }

  void _mergeCustomers(List<Customer> incoming) {
    final existingById = {
      for (final customer in customers) customer.id: customer,
    };
    final next = <Customer>[];
    for (final customer in incoming) {
      final existing = existingById[customer.id];
      if (existing == null) {
        next.add(customer);
      } else {
        existing.updateFrom(customer);
        next.add(existing);
      }
    }
    customers
      ..clear()
      ..addAll(next);
  }

  void _clearSessionData() {
    _ordersById.clear();
    customers.clear();
    ordersReady = false;
    ordersError = null;
    customersReady = false;
    customersError = null;
    statsReady = false;
    statsError = null;
    totalContainers = 0;
    withCustomers = 0;
    returnedToday = 0;
    notReturned = 0;
  }

  String _messageFor(Object error) => _repository.errorMessage(error);

  static int _intValue(Object? value) => (value as num?)?.toInt() ?? 0;

  static bool _isToday(DateTime value) {
    final now = DateTime.now();
    final local = value.toLocal();
    return local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
  }
}
