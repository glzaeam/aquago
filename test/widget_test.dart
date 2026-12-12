import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aquago/main.dart';
import 'package:aquago/data/app_store.dart';
import 'package:aquago/models/order.dart';
import 'package:aquago/models/user_profile.dart';
import 'package:aquago/models/user_role.dart';
import 'package:aquago/models/product.dart';
import 'package:aquago/screens/splash/splash_screen.dart';
import 'package:aquago/services/order_repository.dart';
import 'package:aquago/widgets/aquago_mark.dart';

void main() {
  testWidgets('AquaGoApp widget tree builds without error', (tester) async {
    // pumpWidget without pumpAndSettle avoids the pending splash-screen timer.
    await tester.pumpWidget(const AquaGoApp());
    // The app should contain the splash screen's animated logo mark.
    expect(find.byType(AquaGoApp), findsOneWidget);
    expect(find.byType(SplashScreen), findsOneWidget);
  });

  testWidgets('SplashScreen renders AquaGoMark', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
    expect(find.byType(AquaGoMark), findsOneWidget);
  });

  test('AppStore uses the signed-in profile when placing an order', () async {
    final store = AppStore(repository: _TestOrderRepository());
    final profile = UserProfile(
      uid: 'google-user',
      name: 'AquaGo Google Customer',
      email: 'customer@example.com',
      phone: '09171234567',
      address: '12 Sample Street',
      role: UserRole.customer,
      createdAt: DateTime(2026),
    );
    await store.start(profile);

    final order = await store.placeOrder(
      product: kProducts.first,
      quantity: 2,
      address: store.currentUserProfile!.address,
      schedule: 'Today',
      payment: PaymentMethod.cash,
    );

    expect(order.customerName, 'AquaGo Google Customer');
    expect(order.phone, '09171234567');
    expect(order.address, '12 Sample Street');
    expect(store.myOrders, contains(order));
    await store.stop();
  });

  test(
    'AppStore preserves an order received before createOrder completes',
    () async {
      final repository = _RacingOrderRepository();
      final store = AppStore(repository: repository);
      final profile = UserProfile(
        uid: 'customer-1',
        name: 'Customer One',
        email: 'customer@example.com',
        phone: '09171234567',
        address: '12 Sample Street',
        role: UserRole.customer,
        createdAt: DateTime(2026),
      );
      await store.start(profile);

      final placedOrder = await store.placeOrder(
        product: kProducts.first,
        quantity: 2,
        address: profile.address,
        schedule: 'Today',
        payment: PaymentMethod.cash,
      );

      expect(identical(placedOrder, repository.streamedOrder), isTrue);
      expect(identical(store.orders.single, repository.streamedOrder), isTrue);
      expect(store.orders.single.status, OrderStatus.preparing);
      await store.stop();
      await repository.close();
    },
  );
}

class _TestOrderRepository extends OrderRepository {
  @override
  Stream<List<Order>> watchOrders(UserProfile user) => Stream.value([]);

  @override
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
  }) async {
    final now = DateTime.now();
    return Order(
      id: 'AG-0001',
      customerName: user.name,
      phone: user.phone,
      address: address,
      product: product,
      quantity: quantity,
      payment: payment,
      schedule: schedule,
      createdAt: now,
      scheduledStart: scheduledStart,
      customerUid: user.uid,
      unitPrice: unitPrice,
      deliveryFee: deliveryFee,
    )..timeline[OrderStatus.pending] = now;
  }
}

class _RacingOrderRepository extends OrderRepository {
  _RacingOrderRepository() {
    final now = DateTime.now();
    streamedOrder = Order(
      id: 'AG-0001',
      customerName: 'Customer One',
      phone: '09171234567',
      address: '12 Sample Street',
      product: kProducts.first,
      quantity: 2,
      payment: PaymentMethod.cash,
      schedule: 'Today',
      createdAt: now,
      customerUid: 'customer-1',
      status: OrderStatus.preparing,
    )..timeline[OrderStatus.preparing] = now;
  }

  final StreamController<List<Order>> _orders = StreamController<List<Order>>(
    sync: true,
  );
  late final Order streamedOrder;

  @override
  Stream<List<Order>> watchOrders(UserProfile user) => _orders.stream;

  @override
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
  }) {
    final now = DateTime.now();
    _orders.add([streamedOrder]);
    return Future.value(
      Order(
        id: streamedOrder.id,
        customerName: user.name,
        phone: user.phone,
        address: address,
        product: product,
        quantity: quantity,
        payment: payment,
        schedule: schedule,
        createdAt: now,
        scheduledStart: scheduledStart,
        customerUid: user.uid,
        unitPrice: unitPrice,
        deliveryFee: deliveryFee,
      )..timeline[OrderStatus.pending] = now,
    );
  }

  Future<void> close() => _orders.close();
}
